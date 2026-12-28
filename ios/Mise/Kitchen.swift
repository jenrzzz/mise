import SwiftUI
import UserNotifications

/// What is going on at the stove: which step each recipe is on, what has
/// been gathered, and the timers running. Kept by the Session, so leaving a
/// cook to look something up and coming back finds it as it was. In memory
/// only: a timer still rings (as a notification) if the app is closed, but
/// the app won't remember the rest.
@MainActor
@Observable
final class Kitchen {
    struct Timer: Identifiable {
        let id = UUID()
        let recipe: Int
        let label: String
        let endsAt: Date
    }

    /// Recipe id → the step it is on, counting from 0; one past the last is done.
    var steps: [Int: Int] = [:]
    /// Recipe id → which of its ingredients are out on the counter.
    var gathered: [Int: Set<Int>] = [:]
    /// When dinner is wanted, if anyone has said.
    var serveAt: Date?
    private(set) var timers: [Timer] = []
    /// Counts timers running out, for the screen to buzz at.
    private(set) var rings = 0

    private var waits: [UUID: Task<Void, Never>] = [:]

    func start(minutes: Int, recipe: Int, label: String) {
        let timer = Timer(recipe: recipe, label: label, endsAt: Date().addingTimeInterval(TimeInterval(minutes * 60)))
        timers.append(timer)
        timers.sort { $0.endsAt < $1.endsAt }
        waits[timer.id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled else { return }
            self?.rings += 1
        }
        notify(timer, in: minutes)
    }

    func stop(_ timer: Timer) {
        timers.removeAll { $0.id == timer.id }
        waits.removeValue(forKey: timer.id)?.cancel()
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [timer.id.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [timer.id.uuidString])
    }

    func startOver(_ recipes: [Int]) {
        for recipe in recipes {
            steps[recipe] = nil
            gathered[recipe] = nil
        }
    }

    /// Signed out: nothing of the last cook's is left.
    func clear() {
        timers.forEach(stop)
        steps = [:]
        gathered = [:]
        serveAt = nil
    }

    /// The sound, and the word if the phone is locked or the app is elsewhere.
    /// Asks to be allowed the first time; refused, the timer still counts on screen.
    private func notify(_ timer: Timer, in minutes: Int) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in
            guard allowed else { return }
            let content = UNMutableNotificationContent()
            content.title = "Time!"
            content.body = timer.label
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(max(1, minutes * 60)), repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: timer.id.uuidString, content: content, trigger: trigger))
        }
    }
}

/// Lets a timer's notification show (and sound) while the app is open, which
/// is where the cook usually is.
final class TimerNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = TimerNotifications()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}
