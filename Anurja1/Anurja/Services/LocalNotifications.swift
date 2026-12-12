import AnurjaKit
import Foundation
import UserNotifications

/// Local notifications that respect the person's quiet hours (spec 11.6).
@MainActor
final class LocalNotifications: NotificationScheduling {
    private let center = UNUserNotificationCenter.current()
    private let quietHours: @MainActor () -> QuietHours

    init(quietHours: @escaping @MainActor () -> QuietHours) {
        self.quietHours = quietHours
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func scheduleDailyReminder(id: String, title: String, body: String, hour: Int, minute: Int) async {
        let quiet = quietHours()
        let (atHour, atMinute) = quiet.contains(hour: hour) ? (quiet.endHour, 0) : (hour, minute)
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: atHour, minute: atMinute), repeats: true)
        try? await center.add(
            UNNotificationRequest(identifier: id, content: content(title: title, body: body), trigger: trigger))
    }

    func alert(id: String, title: String, body: String) async {
        let now = Date()
        let deliverAt = quietHours().nextAllowed(after: now)
        let trigger: UNNotificationTrigger? =
            deliverAt > now
            ? UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: deliverAt),
                repeats: false)
            : nil
        // The same id replaces a pending request, and an id already shown
        // today is skipped, so an alert is sent at most once.
        let delivered = await center.deliveredNotifications().map(\.request.identifier)
        guard !delivered.contains(id) else { return }
        try? await center.add(
            UNNotificationRequest(identifier: id, content: content(title: title, body: body), trigger: trigger))
    }

    func cancel(id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    private func content(title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        return content
    }
}
