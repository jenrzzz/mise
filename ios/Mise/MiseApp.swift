import SwiftUI
import UserNotifications

/// Mise on a phone: the household's recipes, the week's plan, the shopping
/// list, and Saffron and Maggie, over the site's JSON API (`/api/v1`) with a
/// key this phone got by signing in (SignIn).
@main
struct MiseApp: App {
    init() {
        Config.share()
        UNUserNotificationCenter.current().delegate = TimerNotifications.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(Session.shared)
                .tint(Theme.accent)
        }
    }
}
