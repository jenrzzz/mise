import Foundation

/// What the share extension needs to speak to Mise as the signed-in app: the
/// server URL and the web view's cookies for it, kept in the App Group.
///
/// Mise has no accounts of its own. The only door is Authelia's forward-auth in
/// front of the site, and what it checks is its session cookie (plus Rails' own
/// session, for CSRF). The extension has no web view and can't sign in, so the
/// app mirrors those cookies here after every page load and when it goes to the
/// background (`CookieMirror`), and the extension sends them along. When
/// Authelia's session lapses the extension is bounced to the portal and says so;
/// opening the app and signing in mirrors fresh ones.
///
/// It also carries one thing back: the progress page of the last capture, which
/// the app opens the next time it comes forward.
///
/// Compiled into both targets (the `Shared` source folder in `project.yml`).
enum ShareSession {
    static let appGroup = "group.place.amber.mise"

    private enum Key {
        static let server = "share_server_url"
        static let cookies = "share_cookies"
        static let syncedAt = "share_cookies_synced_at"
        static let pendingCapture = "share_pending_capture_url"
        static let pendingCaptureAt = "share_pending_capture_at"
    }

    struct Session {
        let server: URL
        let cookies: [HTTPCookie]
        let syncedAt: Date?
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    // MARK: Cookies

    /// The mirrored session, or nil before the app has loaded a page (or once
    /// every cookie it mirrored has expired).
    static var current: Session? {
        guard let defaults,
              let raw = defaults.string(forKey: Key.server),
              let server = URL(string: raw),
              let data = defaults.data(forKey: Key.cookies),
              let stored = try? JSONDecoder().decode([StoredCookie].self, from: data)
        else { return nil }
        let now = Date()
        let cookies = stored
            .filter { $0.expires.map { $0 > now } ?? true }
            .compactMap(\.cookie)
        guard !cookies.isEmpty else { return nil }
        return Session(server: server, cookies: cookies, syncedAt: defaults.object(forKey: Key.syncedAt) as? Date)
    }

    /// Replace the mirror with the cookies a request to `server` would carry.
    static func store(_ cookies: [HTTPCookie], server: URL) {
        guard let defaults else { return }
        let stored = cookies.filter { applies($0, to: server) }.map(StoredCookie.init)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(server.absoluteString, forKey: Key.server)
        defaults.set(data, forKey: Key.cookies)
        defaults.set(Date(), forKey: Key.syncedAt)
    }

    /// RFC 6265 domain matching: Authelia's cookie is usually set on the parent
    /// domain (`.amber.place`), Rails' on the host itself.
    static func applies(_ cookie: HTTPCookie, to server: URL) -> Bool {
        guard let host = server.host?.lowercased() else { return false }
        var domain = cookie.domain.lowercased()
        if domain.hasPrefix(".") { domain.removeFirst() }
        return host == domain || host.hasSuffix("." + domain)
    }

    /// The parts of a cookie a request needs, in a form that survives
    /// `UserDefaults` (`HTTPCookie.properties` holds values a plist can't).
    private struct StoredCookie: Codable {
        let name: String
        let value: String
        let domain: String
        let path: String
        let expires: Date?
        let secure: Bool

        init(_ cookie: HTTPCookie) {
            name = cookie.name
            value = cookie.value
            domain = cookie.domain
            path = cookie.path
            expires = cookie.expiresDate
            secure = cookie.isSecure
        }

        var cookie: HTTPCookie? {
            var properties: [HTTPCookiePropertyKey: Any] = [
                .name: name, .value: value, .domain: domain, .path: path,
            ]
            if let expires { properties[.expires] = expires }
            if secure { properties[.secure] = "TRUE" }
            return HTTPCookie(properties: properties)
        }
    }

    // MARK: Pending capture

    /// The extension started a capture; its progress page is worth showing when
    /// the app next comes forward.
    static func notePendingCapture(_ url: URL) {
        guard let defaults else { return }
        defaults.set(url.absoluteString, forKey: Key.pendingCapture)
        defaults.set(Date(), forKey: Key.pendingCaptureAt)
    }

    /// The pending capture's page, once: cleared as it's read. An hour old and
    /// it's stale — the recipe is long since in the collection.
    static func takePendingCapture(maxAge: TimeInterval = 3600) -> URL? {
        guard let defaults, let raw = defaults.string(forKey: Key.pendingCapture) else { return nil }
        let at = defaults.object(forKey: Key.pendingCaptureAt) as? Date ?? .distantPast
        defaults.removeObject(forKey: Key.pendingCapture)
        defaults.removeObject(forKey: Key.pendingCaptureAt)
        guard Date().timeIntervalSince(at) < maxAge else { return nil }
        return URL(string: raw)
    }
}
