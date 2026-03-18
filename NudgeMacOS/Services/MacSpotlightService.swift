import Foundation
import CoreSpotlight
import UniformTypeIdentifiers

final class MacSpotlightService {
    static let shared = MacSpotlightService()
    private init() {}

    private let remindersDomain = "com.nudge.reminders"
    private let eventsDomain = "com.nudge.events"

    // MARK: - Index Reminders

    func indexReminders(_ reminders: [MacReminder]) {
        let items: [CSSearchableItem] = reminders.map { reminder in
            let attributeSet = CSSearchableItemAttributeSet(contentType: .text)
            attributeSet.title = reminder.title
            attributeSet.contentDescription = reminder.notes ?? ""
            attributeSet.keywords = ["reminder", "nudge"]

            return CSSearchableItem(
                uniqueIdentifier: "reminder-\(reminder.id.uuidString)",
                domainIdentifier: remindersDomain,
                attributeSet: attributeSet
            )
        }

        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [remindersDomain]) { _ in
            CSSearchableIndex.default().indexSearchableItems(items) { error in
                if let error = error {
                    print("MacSpotlightService: failed to index reminders: \(error)")
                }
            }
        }
    }

    // MARK: - Index Events

    func indexEvents(_ events: [MacEvent]) {
        let items: [CSSearchableItem] = events.map { event in
            let attributeSet = CSSearchableItemAttributeSet(contentType: .text)
            attributeSet.title = event.title
            attributeSet.contentDescription = event.location ?? event.notes ?? ""
            attributeSet.keywords = ["event", "calendar", "nudge"]

            return CSSearchableItem(
                uniqueIdentifier: "event-\(event.id.uuidString)",
                domainIdentifier: eventsDomain,
                attributeSet: attributeSet
            )
        }

        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [eventsDomain]) { _ in
            CSSearchableIndex.default().indexSearchableItems(items) { error in
                if let error = error {
                    print("MacSpotlightService: failed to index events: \(error)")
                }
            }
        }
    }

    // MARK: - Delete All

    func deleteAll() {
        CSSearchableIndex.default().deleteSearchableItems(
            withDomainIdentifiers: [remindersDomain, eventsDomain]
        ) { error in
            if let error = error {
                print("MacSpotlightService: failed to delete all: \(error)")
            }
        }
    }
}
