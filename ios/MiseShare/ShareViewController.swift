import UIKit
import UniformTypeIdentifiers
import os

/// The share sheet's Mise entry. Takes a shared link — or a recipe's text, from
/// Notes or a message — and hands it to `POST /recipes/capture`, the same AI
/// intake as the site's "Paste it, link it" box. Shows one line about how that
/// went and gets out of the way; the chefs extract the recipe in the
/// background, and the app opens its progress page next time it comes forward.
///
/// It speaks as the signed-in app, with the cookies the app mirrored into the
/// App Group (`ShareSession`): one GET for a page's CSRF token (which also shows
/// whether Authelia still lets us in), then the POST.
final class ShareViewController: UIViewController {
    private let log = Logger(subsystem: "place.amber.mise", category: "share")

    private let card = UIView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var finished = false

    /// What was shared, as the capture box would take it.
    private struct Shared {
        let input: String
        /// "example.com" or "your notes", for the card.
        let label: String
    }

    private enum Outcome {
        case captured(label: String)
        case failed(String)

        static let signedOut = Outcome.failed("Mise needs you signed in again. Open the app, sign in, then share.")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        buildCard()
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))

        Task { await run() }
    }

    // MARK: Flow

    private func run() async {
        guard let session = ShareSession.current else {
            show(.failed("Open Mise and sign in first, then share again."))
            return
        }
        guard let shared = await sharedInput() else {
            show(.failed("Nothing to capture here — Mise wants a link or a recipe's text."))
            return
        }

        show(working: shared.label)
        do {
            show(try await capture(shared, with: session))
        } catch {
            log.error("capture failed: \(error.localizedDescription, privacy: .public)")
            show(.failed("Couldn't reach Mise: \(error.localizedDescription)"))
        }
    }

    /// The first web link attached, else shared text. Text that is mostly a
    /// link ("Look at this! https://…") is sent as the link; a recipe pasted
    /// with its source URL somewhere inside goes whole — the capture reads both.
    private func sharedInput() async -> Shared? {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }

        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            if let url = await load(provider, as: UTType.url) as? URL, url.scheme?.hasPrefix("http") == true {
                return Shared(input: url.absoluteString, label: url.host ?? "the link")
            }
        }
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            let text: String?
            switch await load(provider, as: UTType.plainText) {
            case let string as String: text = string
            case let data as Data: text = String(data: data, encoding: .utf8)
            default: text = nil
            }
            guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { continue }
            if let found = Self.firstLink(in: text) {
                let (link, range) = found
                var rest = text
                rest.removeSubrange(range)
                if rest.trimmingCharacters(in: .whitespacesAndNewlines).count < 200 {
                    return Shared(input: link.absoluteString, label: link.host ?? "the link")
                }
            }
            return Shared(input: text, label: "your notes")
        }
        return nil
    }

    private func load(_ provider: NSItemProvider, as type: UTType) async -> NSSecureCoding? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                continuation.resume(returning: item)
            }
        }
    }

    static func firstLink(in text: String) -> (URL, Range<String.Index>)? {
        guard let range = text.range(of: #"https?://[^\s<>"']+"#, options: .regularExpression),
              let url = URL(string: String(text[range]))
        else { return nil }
        return (url, range)
    }

    // MARK: Request

    private func capture(_ shared: Shared, with session: ShareSession.Session) async throws -> Outcome {
        // Its own jar, seeded with the app's cookies, so Rails' session cookie
        // from the GET (if it rotates) rides on the POST.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.httpCookieAcceptPolicy = .always
        session.cookies.forEach { config.httpCookieStorage?.setCookie($0) }
        let urlSession = URLSession(configuration: config)
        defer { urlSession.finishTasksAndInvalidate() }

        // 1. A page, for the CSRF token. Authelia answers a lapsed session with
        //    its portal (a redirect off the host) or a 401.
        let page = URL(string: "/recipes/new", relativeTo: session.server)!.absoluteURL
        var get = URLRequest(url: page)
        get.mainDocumentURL = page
        get.setValue("text/html", forHTTPHeaderField: "Accept")
        let (html, pageResponse) = try await urlSession.data(for: get)
        let pageStatus = (pageResponse as? HTTPURLResponse)?.statusCode ?? 0
        guard Self.sameHost(pageResponse.url, session.server), pageStatus != 401 else { return .signedOut }
        guard pageStatus == 200 else { return .failed("Mise answered \(pageStatus).") }
        guard let token = Self.csrfToken(in: String(decoding: html, as: UTF8.self)) else {
            return .failed("Mise's page came back without a form token. Open the app and try again.")
        }

        // 2. The capture.
        let endpoint = URL(string: "/recipes/capture", relativeTo: session.server)!.absoluteURL
        var post = URLRequest(url: endpoint)
        post.httpMethod = "POST"
        post.mainDocumentURL = page
        post.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        post.setValue("application/json", forHTTPHeaderField: "Accept")
        post.setValue(token, forHTTPHeaderField: "X-CSRF-Token")
        post.httpBody = Data("input=\(Self.formEncode(shared.input))".utf8)

        let (data, response) = try await urlSession.data(for: post)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let error = json?["error"] as? String
        guard Self.sameHost(response.url, session.server) else { return .signedOut }

        switch status {
        case 202:
            if let raw = json?["url"] as? String, let url = URL(string: raw) {
                ShareSession.notePendingCapture(url)
            }
            return .captured(label: shared.label)
        case 401, 403:
            return .signedOut
        case 422 where error == nil:
            // Rails' bad-token page, not the controller's answer.
            return .failed("Mise turned the request away (a stale form token). Open the app once, then share again.")
        case 422, 503:
            return .failed(error ?? "Mise couldn't take that.")
        default:
            return .failed("Mise answered \(status).")
        }
    }

    private static func sameHost(_ url: URL?, _ server: URL) -> Bool {
        url?.host?.lowercased() == server.host?.lowercased()
    }

    /// `<meta name="csrf-token" content="…">` from `csrf_meta_tags`.
    static func csrfToken(in html: String) -> String? {
        let pattern = #"<meta name="csrf-token" content="([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let range = Range(match.range(at: 1), in: html)
        else { return nil }
        return String(html[range])
    }

    /// `application/x-www-form-urlencoded`: everything but the unreserved set
    /// escaped, `+` and `&` included.
    static func formEncode(_ value: String) -> String {
        let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    // MARK: UI

    private func buildCard() {
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = ShellTheme.surface
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 1
        card.layer.borderColor = ShellTheme.border.resolvedColor(with: traitCollection).cgColor
        view.addSubview(card)

        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = ShellTheme.text
        titleLabel.numberOfLines = 0
        titleLabel.textAlignment = .center

        detailLabel.font = .systemFont(ofSize: 13)
        detailLabel.textColor = ShellTheme.muted
        detailLabel.numberOfLines = 0
        detailLabel.textAlignment = .center

        spinner.color = ShellTheme.accent
        spinner.hidesWhenStopped = true

        let stack = UIStackView(arrangedSubviews: [spinner, titleLabel, detailLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
            card.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24),
        ])

        card.alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) {
            self.card.alpha = 1
            self.card.transform = .identity
        }
    }

    private func show(working label: String) {
        spinner.startAnimating()
        titleLabel.text = "Taking it to the kitchen…"
        detailLabel.text = label
    }

    private func show(_ outcome: Outcome) {
        spinner.stopAnimating()
        switch outcome {
        case .captured(let label):
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            titleLabel.text = "In the kitchen."
            titleLabel.textColor = ShellTheme.herb
            detailLabel.text = "Saffron's reading \(label). It'll be in your recipes in a minute."
            scheduleFinish(after: 1.6)
        case .failed(let message):
            titleLabel.text = "Not this time."
            titleLabel.textColor = ShellTheme.text
            detailLabel.text = message
            scheduleFinish(after: 3.2)
        }
    }

    private func scheduleFinish(after seconds: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in self?.finish() }
    }

    /// A tap dismisses once there's an answer; mid-request it would drop the POST.
    @objc private func tapped() {
        guard !spinner.isAnimating else { return }
        finish()
    }

    private func finish() {
        guard !finished, view.window != nil else { return }
        finished = true
        UIView.animate(withDuration: 0.18, animations: {
            self.card.alpha = 0
            self.view.backgroundColor = .clear
        }, completion: { _ in
            self.extensionContext?.completeRequest(returningItems: nil)
        })
    }
}
