import UIKit
import WebKit
import os

/// The app's root: a native tab bar over four web views (`ShellSection`), in
/// place of the web app's own bottom nav and sidebar, which the layout drops
/// when it sees the `MiseShell` user agent.
///
/// Beyond the tabs it keeps the share extension supplied (`CookieMirror` after
/// page loads and on the way to the background), opens a capture the extension
/// started when the app next comes forward, and rebuilds everything when the
/// server URL changes in Settings.
final class TabsController: UITabBarController {
    private let log = Logger(subsystem: "place.amber.mise", category: "shell")
    /// Not `tabs`: UITabBarController has its own (`[UITab]`, iOS 18).
    private var webTabs: [WebTabViewController] = []
    private var mirrorTask = UIBackgroundTaskIdentifier.invalid
    private var loadedServer: URL?
    #if DEBUG
    private var probeRan = false
    #endif

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        view.backgroundColor = ShellTheme.background
        styleTabBar()
        buildTabs()
        openPendingCapture()
        observeLifecycle()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Shakes go to the first responder and up the chain; when nothing in a
        // page has focus, that has to be us.
        becomeFirstResponder()
    }

    private func styleTabBar() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = ShellTheme.surface
        appearance.shadowColor = ShellTheme.border
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = ShellTheme.accent
    }

    /// Fresh tabs — and fresh web views — for the current server. Each loads
    /// when first shown, so a cold launch meets the sign-in portal once, not
    /// four times.
    private func buildTabs() {
        loadedServer = ShellSettings.serverURL
        webTabs = ShellSection.allCases.map { section in
            let tab = WebTabViewController(section: section)
            tab.onSignedIn = { [weak self, weak tab] in
                self?.webTabs.filter { $0 !== tab }.forEach { $0.retryIfSignedOut() }
            }
            tab.onPageLoaded = { [weak self] webView in
                self?.pageLoaded(webView)
            }
            return tab
        }
        setViewControllers(webTabs, animated: false)
        selectedIndex = ShellSection.recipes.rawValue
    }

    private func pageLoaded(_ webView: WKWebView) {
        Task { await CookieMirror.sync() }
        runProbeIfRequested(in: webView)
    }

    // MARK: Foreground / background

    private func observeLifecycle() {
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(willEnterForeground),
            name: UIApplication.willEnterForegroundNotification, object: nil
        )
        center.addObserver(
            self, selector: #selector(didEnterBackground),
            name: UIApplication.didEnterBackgroundNotification, object: nil
        )
    }

    @objc private func willEnterForeground() {
        // Settings edits happen in another app; this is the first chance to see one.
        if loadedServer != ShellSettings.serverURL {
            log.info("server URL changed; rebuilding tabs")
            buildTabs()
        }
        openPendingCapture()
    }

    /// Leaving the app is usually the moment before a share, so the extension
    /// should have the freshest cookies — Turbo visits and fetches can set them
    /// without a full page load to trigger a sync.
    @objc private func didEnterBackground() {
        guard mirrorTask == .invalid else { return }
        mirrorTask = UIApplication.shared.beginBackgroundTask(withName: "mirror cookies") { [weak self] in
            self?.endMirrorTask()
        }
        Task { [weak self] in
            await CookieMirror.sync()
            self?.endMirrorTask()
        }
    }

    private func endMirrorTask() {
        guard mirrorTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(mirrorTask)
        mirrorTask = .invalid
    }

    /// The share extension started a capture since the app was last forward:
    /// show its progress page (which becomes the recipe once it's done).
    private func openPendingCapture() {
        // Only the path is trusted: the host in the server's answer is whatever
        // Host header reached Rails, which a proxy may have rewritten.
        guard let shared = ShareSession.takePendingCapture(), shared.path.hasPrefix("/recipe_captures/"),
              let url = URL(string: shared.path, relativeTo: ShellSettings.serverURL)?.absoluteURL
        else { return }
        log.info("opening the shared capture \(url.path, privacy: .public)")
        selectedIndex = ShellSection.recipes.rawValue
        webTabs[ShellSection.recipes.rawValue].load(url)
    }

    // MARK: Developer menu

    override var canBecomeFirstResponder: Bool { true }

    /// Shake for a small menu: reload, the section's front page, Settings.
    /// Enough for when a page wedges, without chrome on every screen.
    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        guard motion == .motionShake, presentedViewController == nil,
              let tab = selectedViewController as? WebTabViewController else { return }
        let synced = ShareSession.current?.syncedAt.map {
            RelativeDateTimeFormatter().localizedString(for: $0, relativeTo: Date())
        } ?? "never"
        let message = [
            ShellSettings.serverURL.absoluteString,
            tab.webView?.url?.path ?? "",
            "Share sign-in mirrored \(synced)",
        ].joined(separator: "\n")

        let sheet = UIAlertController(title: "Mise", message: message, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Reload", style: .default) { _ in tab.webView?.reload() })
        sheet.addAction(UIAlertAction(title: "\(tab.section.title) home", style: .default) { _ in
            tab.load(tab.section.url(on: ShellSettings.serverURL))
        })
        sheet.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        present(sheet, animated: true)
    }

    // MARK: Debug probes
    //
    // `xcrun simctl launch booted place.amber.mise -MiseProbeJS "<js>"` evaluates
    // the snippet (an async function body; `return` the value) once the first
    // server page loads and logs the result under subsystem place.amber.mise.
    // Launch arguments of the form `-Key value` land in UserDefaults, so
    // `-server_url http://localhost:3000` works the same way.

    private func runProbeIfRequested(in webView: WKWebView) {
        #if DEBUG
        guard !probeRan, let js = UserDefaults.standard.string(forKey: "MiseProbeJS"), !js.isEmpty else { return }
        probeRan = true
        webView.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { [log] outcome in
            switch outcome {
            case .success(let value):
                log.notice("MiseProbe result: \(String(describing: value), privacy: .public)")
            case .failure(let error):
                log.error("MiseProbe error: \(error.localizedDescription, privacy: .public)")
            }
        }
        #endif
    }
}

// MARK: - UITabBarControllerDelegate

extension TabsController: UITabBarControllerDelegate {
    /// Tapping the tab you're on goes back to its front page, as a tab bar should.
    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        if viewController === selectedViewController, let tab = viewController as? WebTabViewController {
            tab.goHome()
        }
        return true
    }
}
