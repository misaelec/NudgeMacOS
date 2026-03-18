import Foundation
import UserNotifications

@MainActor
final class MacAlarmService {
    static let shared = MacAlarmService()
    private init() {}

    // MARK: - Authorization

    var authorizationStatus: UNAuthorizationStatus = .notDetermined

    func requestAuthorization() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus

        guard settings.authorizationStatus == .notDetermined else { return }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        authorizationStatus = granted ? .authorized : .denied
    }

    // MARK: - Schedule

    /// Schedules a notification alarm for `event`. `offsetMinutes = 0` fires at event time.
    @discardableResult
    func scheduleAlarm(for event: MacEvent, offsetMinutes: Int) async throws -> String {
        let alarmDate: Date
        if offsetMinutes > 0 {
            alarmDate = event.date.addingTimeInterval(-TimeInterval(offsetMinutes * 60))
        } else {
            alarmDate = event.date
        }

        guard alarmDate > Date() else {
            throw MacAlarmError.dateInPast
        }

        let center = UNUserNotificationCenter.current()
        let alarmId = "mac-event-alarm-\(event.id.uuidString)"

        let content = UNMutableNotificationContent()
        content.title = event.title
        if offsetMinutes > 0 {
            content.subtitle = "\(offsetMinutes) min before"
        }
        content.body = event.location ?? event.meetingLink ?? "Event reminder"
        content.sound = .default
        content.userInfo = ["eventId": event.id.uuidString, "type": "event"]
        content.interruptionLevel = .timeSensitive

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: alarmDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: alarmId, content: content, trigger: trigger)

        // Remove any existing alarm for this event first
        center.removePendingNotificationRequests(withIdentifiers: [alarmId])
        try await center.add(request)

        return alarmId
    }

    // MARK: - Cancel

    func cancelAlarm(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    func cancelAlarmForEvent(_ event: MacEvent) {
        guard let alarmId = event.systemAlarmId else { return }
        cancelAlarm(id: alarmId)
    }

    // MARK: - Update

    func updateAlarm(for event: MacEvent) async {
        cancelAlarmForEvent(event)

        guard event.hasSystemAlarm else {
            event.systemAlarmId = nil
            return
        }

        do {
            let newId = try await scheduleAlarm(for: event, offsetMinutes: event.systemAlarmOffset)
            event.systemAlarmId = newId
        } catch {
            event.systemAlarmId = nil
            print("MacAlarmService schedule failed: \(error)")
        }
    }
}

// MARK: - Errors

enum MacAlarmError: LocalizedError {
    case dateInPast

    var errorDescription: String? {
        switch self {
        case .dateInPast: return "Cannot set an alarm for a past date."
        }
    }
}
