import UIKit
import WebKit
import os

/// One section of Mise — recipes, the plan, the list, the chefs — in its own
/// web view, so each tab keeps its place while you visit the others. Pages
/// carry their own back links; a swipe from the edge goes back too.
///
/// Sign-in happens in here: the first load of the site meets Authelia's
/// forward-auth and is redirected to the portal, which the web view shows like
/// any other page. When a tab lands back on the server after time on the
/// portal, `onSignedIn` lets the others retry (they share one cookie store).
final class WebTabViewController: UIViewController {
    let section: ShellSection

    /// A page on the server finished loading after this tab had been off it —
    /// on the sign-in portal, in practice.
    var onSignedIn: (() -> Void)?
    /// A page on the server finished loading (a full load; Turbo visits don't
    /// come through the navigation delegate).
    var onPageLoaded: ((WKWebView) -> Void)?

    private let log = Logger(subsystem: "place.amber.mise", category: "shell")
    private(set) var webView: WKWebView!
    private let refreshControl = UIRefreshControl()
    private var errorView: ShellErrorView?
    /// Somewhere to go before the view exists (tabs load lazily).
    private var pendingURL: URL?
    private var wasOffServer = false

    init(section: ShellSection) {
        self.section = section
        super.init(nibName: nil, bundle: nil)
        tabBarItem = section.tabBarItem
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ShellTheme.background

        webView = makeWebView()
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: safe.topAnchor),
            webView.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
        ])

        refreshControl.tintColor = ShellTheme.accent
        refreshControl.addAction(UIAction { [weak self] _ in self?.webView.reload() }, for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        load(pendingURL ?? section.url(on: ShellSettings.serverURL))
        pendingURL = nil
    }

    private func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.applicationNameForUserAgent = ShellSettings.applicationNameForUserAgent
        config.allowsInlineMediaPlayback = true
        config.websiteDataStore = .default()   // persistent and shared by every tab: one sign-in
        config.preferences.isElementFullscreenEnabled = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = ShellTheme.background
        webView.scrollView.backgroundColor = ShellTheme.background
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        webView.allowsBackForwardNavigationGestures = true
        #if DEBUG
        webView.isInspectable = true
        #endif
        return webView
    }

    // MARK: Navigation

    /// Load `url` here — now, or when the tab is first shown.
    func load(_ url: URL) {
        guard isViewLoaded else {
            pendingURL = url
            return
        }
        hideError()
        log.info("\(self.section.title, privacy: .public): loading \(url.absoluteString, privacy: .public)")
        webView.load(URLRequest(url: url))
    }

    /// The tab was tapped while showing: back to the section's front page, or,
    /// already there, to the top of it.
    func goHome() {
        guard isViewLoaded else { return }
        if webView.url?.path == section.path, errorView == nil {
            webView.scrollView.setContentOffset(.zero, animated: true)
        } else {
            load(section.url(on: ShellSettings.serverURL))
        }
    }

    /// Another tab just signed in: if this one is stuck on the portal (or an
    /// error), start over now that the cookie is there.
    func retryIfSignedOut() {
        guard isViewLoaded else { return }
        if errorView != nil || !ShellSettings.isServerHost(webView.url) {
            load(section.url(on: ShellSettings.serverURL))
        }
    }

    // MARK: Error state

    private func showError(_ message: String) {
        hideError()
        let errorView = ShellErrorView(message: message) { [weak self] in
            guard let self else { return }
            self.load(self.webView.url ?? self.section.url(on: ShellSettings.serverURL))
        }
        errorView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(errorView)
        NSLayoutConstraint.activate([
            errorView.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            errorView.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            errorView.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.8),
        ])
        self.errorView = errorView
    }

    private func hideError() {
        errorView?.removeFromSuperview()
        errorView = nil
    }
}

// MARK: - WKNavigationDelegate

extension WebTabViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = action.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }
        // tel:, mailto:, maps — whatever the system handles.
        if !["http", "https", "about", "blob", "data"].contains(scheme) {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        // A link from a Mise page to another site (a recipe's source) opens in
        // Safari. Redirects — Authelia's portal and back — aren't link taps and
        // stay here, as does everything tapped on the portal itself.
        if action.navigationType == .linkActivated,
           !ShellSettings.isServerHost(url), ShellSettings.isServerHost(webView.url) {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refreshControl.endRefreshing()
        hideError()
        guard ShellSettings.isServerHost(webView.url) else {
            wasOffServer = true
            return
        }
        if wasOffServer {
            wasOffServer = false
            log.notice("\(self.section.title, privacy: .public): back on the server after the portal")
            onSignedIn?()
        }
        onPageLoaded?(webView)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ error: Error) {
        refreshControl.endRefreshing()
        let nsError = error as NSError
        // A load superseded by another (a second tap) or cancelled by the policy
        // above (code 102, "frame load interrupted") isn't worth a screen.
        if nsError.domain == NSURLErrorDomain, nsError.code == NSURLErrorCancelled { return }
        if nsError.domain == "WebKitErrorDomain", nsError.code == 102 { return }
        log.error("\(self.section.title, privacy: .public): load failed: \(nsError.localizedDescription, privacy: .public)")
        showError(nsError.localizedDescription)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // WebKit killed the content process (memory pressure, usually). Fetch the
        // page fresh rather than leaving a blank tab.
        log.warning("\(self.section.title, privacy: .public): web content process terminated; reloading")
        if let url = webView.url {
            webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
        } else {
            load(section.url(on: ShellSettings.serverURL))
        }
    }
}

// MARK: - WKUIDelegate

extension WebTabViewController: WKUIDelegate {
    /// `target="_blank"` and `window.open`: our pages in this tab, anyone
    /// else's in Safari.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = action.request.url {
            if ShellSettings.isServerHost(url) {
                load(url)
            } else {
                UIApplication.shared.open(url)
            }
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let presenter = panelPresenter else { return completionHandler() }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        presenter.present(alert, animated: true)
    }

    /// Turbo's `data-turbo-confirm` ("Delete this recipe?") lands here.
    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let presenter = panelPresenter else { return completionHandler(false) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        presenter.present(alert, animated: true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        guard let presenter = panelPresenter else { return completionHandler(nil) }
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        presenter.present(alert, animated: true)
    }

    /// Who can show a JavaScript panel right now, or nil: a tab that isn't on
    /// screen, or one under the shake menu. WebKit raises if a panel's
    /// completion handler is dropped, so those answer at once instead.
    private var panelPresenter: UIViewController? {
        guard viewIfLoaded?.window != nil else { return nil }
        let presenter = tabBarController ?? self
        return presenter.presentedViewController == nil ? presenter : nil
    }
}
