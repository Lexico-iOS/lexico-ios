import Foundation
import UserNotifications

/// The daily learning reminder from Parent Settings: one local notification a day at the
/// chosen time. Nothing leaves the iPad. iOS asks the parent for permission the first time.
enum ReminderService {
    private static let id = "daily-learning-reminder"

    /// Turns the reminder on at `minutes` after midnight. Returns false if notifications are not allowed.
    static func schedule(minutes: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }

        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        let name = ChildNameStore.shared.hasName ? ChildNameStore.shared.name : "your child"
        content.title = "Time to practise letters"
        content.body = "10 minutes with \(name) today is enough."
        content.sound = .default

        var time = DateComponents()
        time.hour = minutes / 60
        time.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
