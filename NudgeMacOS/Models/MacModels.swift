import Foundation
import SwiftData

// MARK: - Reminder

@Model
final class MacReminder {
    @Attribute(.unique) var id: UUID = UUID()
    var title: String
    var notes: String?
    var dueDate: Date?
    var isCompleted: Bool = false
    var priority: Int = 0  // 0=none, 1=low, 2=medium, 3=high
    var completedAt: Date?
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var tags: [MacTag]?

    init(title: String, notes: String? = nil, dueDate: Date? = nil, priority: Int = 0) {
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.priority = priority
    }

    var priorityLabel: String {
        switch priority {
        case 1: return "Low"
        case 2: return "Medium"
        case 3: return "High"
        default: return "None"
        }
    }

    var priorityColor: String {
        switch priority {
        case 1: return "blue"
        case 2: return "orange"
        case 3: return "red"
        default: return "clear"
        }
    }
}

// MARK: - Event

@Model
final class MacEvent {
    @Attribute(.unique) var id: UUID = UUID()
    var title: String
    var notes: String?
    var date: Date
    var endDate: Date?
    var location: String?
    var meetingLink: String?
    var hasAlarm: Bool = false
    var alarmOffsets: [Int] = []
    var hasSystemAlarm: Bool = false
    var systemAlarmOffset: Int = 0   // 0 = at event time, n = n minutes before
    var systemAlarmId: String? = nil // UNUserNotificationCenter identifier
    var calendarId: String?   // "google" for Google-synced events
    var isAllDay: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var tags: [MacTag]?

    init(title: String, date: Date, endDate: Date? = nil) {
        self.title = title
        self.date = date
        self.endDate = endDate
    }

    var isGoogleEvent: Bool { calendarId == "google" }
}

// MARK: - Journal Entry

@Model
final class MacJournalEntry {
    @Attribute(.unique) var id: UUID = UUID()
    var content: String
    var mood: Int = 3  // 1-5
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(content: String, mood: Int = 3) {
        self.content = content
        self.mood = mood
    }

    var moodEmoji: String {
        switch mood {
        case 1: return "😞"
        case 2: return "😕"
        case 3: return "😐"
        case 4: return "😊"
        case 5: return "😄"
        default: return "😐"
        }
    }

    var moodLabel: String {
        switch mood {
        case 1: return "Awful"
        case 2: return "Bad"
        case 3: return "Okay"
        case 4: return "Good"
        case 5: return "Great"
        default: return "Okay"
        }
    }
}

// MARK: - Tag

@Model
final class MacTag {
    @Attribute(.unique) var id: UUID = UUID()
    var name: String
    var colorHex: String = "#0086E3"
    var createdAt: Date = Date()

    init(name: String, colorHex: String = "#0086E3") {
        self.name = name
        self.colorHex = colorHex
    }
}

// MARK: - Focus Session

@Model
final class MacFocusSession {
    @Attribute(.unique) var id: UUID = UUID()
    var durationMinutes: Int
    var completedAt: Date = Date()

    init(durationMinutes: Int) {
        self.durationMinutes = durationMinutes
    }
}

// MARK: - Objective (OKR)

@Model
final class MacObjective {
    @Attribute(.unique) var id: UUID = UUID()
    var title: String
    var objectiveDescription: String = ""
    var category: String = "personal"   // career/health/personal/financial/relationships/learning/creative/other
    var priority: String = "medium"     // high/medium/low
    var status: String = "notStarted"   // notStarted/inProgress/atRisk/completed/abandoned
    var startDate: Date = Date()
    var targetDate: Date?
    var completedDate: Date?
    var keyResults: [MacKeyResult]?
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(title: String) {
        self.title = title
    }

    var progress: Double {
        guard let krs = keyResults, !krs.isEmpty else { return 0 }
        let avg = krs.map { $0.progress }.reduce(0, +) / Double(krs.count)
        return avg
    }
}

// MARK: - Key Result

@Model
final class MacKeyResult {
    @Attribute(.unique) var id: UUID = UUID()
    var title: String
    var currentValue: Double = 0
    var targetValue: Double = 100
    var unit: String = "%"
    var isCompleted: Bool = false
    var createdAt: Date = Date()

    init(title: String) {
        self.title = title
    }

    var progress: Double {
        guard targetValue > 0 else { return 0 }
        return min(max(currentValue / targetValue, 0), 1)
    }
}

// MARK: - Fear Objective

@Model
final class MacFearObjective {
    @Attribute(.unique) var id: UUID = UUID()
    var fear: String
    var preventWhat: String = ""
    var repairWhat: String = ""
    var status: String = "identified"  // identified/inProgress/resolved/dismissed
    var actionSteps: [MacFearActionStep]?
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(fear: String) {
        self.fear = fear
    }

    var completedStepCount: Int {
        actionSteps?.filter { $0.isCompleted }.count ?? 0
    }

    var totalStepCount: Int {
        actionSteps?.count ?? 0
    }
}

// MARK: - Fear Action Step

@Model
final class MacFearActionStep {
    @Attribute(.unique) var id: UUID = UUID()
    var title: String
    var isCompleted: Bool = false
    var createdAt: Date = Date()

    init(title: String) {
        self.title = title
    }
}
