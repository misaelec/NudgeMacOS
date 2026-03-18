import Foundation
import UserNotifications

@MainActor
final class MacNotificationService {
    static let shared = MacNotificationService()
    private init() {}

    private let center = UNUserNotificationCenter.current()

    // MARK: - Authorization

    func requestAuthorization() async {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    // MARK: - Reminder Notifications

    func scheduleReminderNotification(_ reminder: MacReminder) {
        guard let dueDate = reminder.dueDate, dueDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = reminder.title
        if let notes = reminder.notes, !notes.isEmpty {
            content.body = notes
        } else {
            content.body = "Reminder due now"
        }
        content.sound = .default
        content.userInfo = ["reminderId": reminder.id.uuidString, "type": "reminder"]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: dueDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let identifier = "reminder-\(reminder.id.uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        Task {
            try? await center.add(request)
        }
    }

    func cancelReminderNotification(_ reminder: MacReminder) {
        let identifier = "reminder-\(reminder.id.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    // MARK: - Daily Summary

    func scheduleDailySummary(pendingCount: Int) {
        cancelDailySummary()

        let content = UNMutableNotificationContent()
        content.title = "Good morning! \u{2600}\u{FE0F}"
        if pendingCount == 0 {
            content.body = "You have no pending reminders today. Great job!"
        } else if pendingCount == 1 {
            content.body = "You have 1 pending reminder. Let's make it happen!"
        } else {
            content.body = "You have \(pendingCount) pending reminders. Time to get things done!"
        }
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = 8
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(
            identifier: "nudge-daily-summary",
            content: content,
            trigger: trigger
        )

        Task {
            try? await center.add(request)
        }
    }

    func cancelDailySummary() {
        center.removePendingNotificationRequests(withIdentifiers: ["nudge-daily-summary"])
    }
}
