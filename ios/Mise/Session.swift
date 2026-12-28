import SwiftUI
import UIKit

enum Tab: Hashable {
    case recipes, plan, shop, chat
}

/// A screen any tab's stack can push.
enum Route: Hashable {
    case recipe(Int)
    /// Several recipes at once (CookView).
    case cook([Int])
    case list(Int)
    case chat(ChatContext)
    case chatArchives
    case chatArchive(Int)

    var isArchive: Bool {
        switch self {
        case .chatArchives, .chatArchive: true
        default: false
        }
    }
}

/// The app's state: the connection to mise, who is signed in, and where each
/// tab is. One instance, on the main actor.
@MainActor
@Observable
final class Session {
    static let shared = Session()

    private(set) var client: MiseClient? = Config.client()
    var isSignedIn: Bool { client != nil }
    private(set) var me: Me?

    var tab = Tab.recipes
    var paths: [Tab: [Route]] = [:]

    /// Where the cooking has got to: steps, ingredients gathered, timers.
    let kitchen = Kitchen()

    /// Bumped when recipes or lists change somewhere a list on another tab
    /// can't see (a capture landing, a list generated from the plan).
    private(set) var recipesChanged = 0
    private(set) var listsChanged = 0

    /// Whether the chefs are in: the server has an AI key. Assumed until it says.
    var ai: Bool { me?.ai ?? true }

    private init() {}

    // MARK: Signing in

    /// Sign in through mise in a browser sheet (SignIn): `authenticate` shows
    /// the sheet and returns the mise://signed-in URL it ended on.
    func signIn(serverURL: String, authenticate: (URL) async throws -> URL) async throws {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: trimmed), url.host != nil else {
            throw MiseClient.Failure(status: 0, message: "That is not a URL.")
        }
        let request = SignIn(server: url, device: UIDevice.current.name)
        let code = try request.code(from: try await authenticate(request.url))
        let session = try await MiseClient(baseURL: url, key: "").appSession(code: code, verifier: request.verifier)
        Config.serverURL = url.absoluteString
        Config.apiKey = session.key
        client = MiseClient(baseURL: url, key: session.key)
        await loadMe()
    }

    /// Tell mise to forget this phone's key, then forget it here.
    func signOut() async {
        try? await client?.signOut()
        forget()
    }

    private func forget() {
        Config.apiKey = nil
        client = nil
        me = nil
        kitchen.clear()
        tab = .recipes
        paths = [:]
    }

    func loadMe() async {
        me = try? await call { try await $0.me() }
    }

    // MARK: Calls

    /// Every request goes through here: a key mise no longer takes (revoked,
    /// or replaced by signing in again elsewhere as this device) signs the
    /// app out instead of failing screen after screen.
    func call<T>(_ work: (MiseClient) async throws -> T) async throws -> T {
        guard let client else { throw MiseClient.Failure(status: 0, message: "Sign in first.") }
        do {
            return try await work(client)
        } catch let failure as MiseClient.Failure where failure.signedOut {
            forget()
            throw failure
        }
    }

    // MARK: Navigation

    func open(_ route: Route, in tab: Tab? = nil) {
        let tab = tab ?? self.tab
        self.tab = tab
        paths[tab, default: []].append(route)
    }

    /// The conversation, wherever it lives: the Chat tab for the kitchen's,
    /// or in place of the screens it was picked from.
    func resume(_ context: ChatContext) {
        var path = paths[tab] ?? []
        while let last = path.last, last.isArchive { path.removeLast() }
        if context == .freeform {
            paths[tab] = path
            paths[.chat] = []
            tab = .chat
        } else {
            if path.last != .chat(context) { path.append(.chat(context)) }
            paths[tab] = path
        }
    }

    func recipesDidChange() { recipesChanged += 1 }
    func listsDidChange() { listsChanged += 1 }

    /// mise://recipe/<id>, mise://list/<id>
    func open(link url: URL) async {
        guard url.scheme == SignIn.callbackScheme, let id = url.pathComponents.dropFirst().first.flatMap({ Int($0) }) else { return }
        // Sheets get out of the way first (closesForLinks). A push that lands
        // while one is still closing comes up as a blank screen.
        linksOpened += 1
        try? await Task.sleep(for: .milliseconds(50))
        for _ in 0..<30 where sheetShowing { try? await Task.sleep(for: .milliseconds(50)) }
        switch url.host {
        case "recipe": paths[.recipes] = [.recipe(id)]; tab = .recipes
        case "list": paths[.shop] = [.list(id)]; tab = .shop
        default: break
        }
    }

    /// Counts links opened, for sheets to close at.
    private(set) var linksOpened = 0

    private var sheetShowing: Bool {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
            .contains { $0.presentedViewController != nil }
    }
}
