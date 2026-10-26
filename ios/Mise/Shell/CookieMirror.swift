import WebKit
import os

/// Copies the web views' cookies for the server into `ShareSession`, where the
/// share extension finds them. All tabs share `WKWebsiteDataStore.default()`,
/// so one store holds Authelia's session and Rails' alike.
@MainActor
enum CookieMirror {
    private static let log = Logger(subsystem: "place.amber.mise", category: "share")

    static func sync() async {
        let server = ShellSettings.serverURL
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
        let applicable = cookies.filter { ShareSession.applies($0, to: server) }
        ShareSession.store(applicable, server: server)
        log.debug("mirrored \(applicable.count) cookies for \(server.host ?? "?", privacy: .public)")
    }
}
