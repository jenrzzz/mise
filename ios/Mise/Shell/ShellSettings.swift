import Foundation

/// The app's one user setting, edited from the iOS Settings app (see
/// `Settings.bundle/Root.plist`) and read here. The default is registered at
/// launch so a fresh install behaves before anyone opens Settings.
enum ShellSettings {
    enum Key {
        static let serverURL = "server_url"
    }

    private static var bundledServerURL: String {
        Bundle.main.object(forInfoDictionaryKey: "MiseDefaultServerURL") as? String ?? "https://mise.amber.place"
    }

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [Key.serverURL: bundledServerURL])
    }

    /// The site the app loads. Falls back to the bundled default when what's
    /// typed in Settings doesn't parse as an absolute URL.
    static var serverURL: URL {
        let raw = (UserDefaults.standard.string(forKey: Key.serverURL) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: raw), url.scheme != nil, url.host != nil {
            return url
        }
        return URL(string: bundledServerURL)!
    }

    static func isServerHost(_ url: URL?) -> Bool {
        guard let host = url?.host else { return false }
        return host.caseInsensitiveCompare(serverURL.host ?? "") == .orderedSame
    }

    /// Replaces WebKit's default application name (`Mobile/15E148`) in the user
    /// agent, keeping that token and adding ours:
    ///
    ///     … (KHTML, like Gecko) Mobile/15E148 MiseShell/0.1.0
    ///
    /// Read by `mise_shell?` in `app/helpers/application_helper.rb`; the layout
    /// then leaves navigation to the tab bar.
    static var applicationNameForUserAgent: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        return "Mobile/15E148 MiseShell/\(version)"
    }
}
