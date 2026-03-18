import Foundation
import SwiftData

@MainActor
final class MacSupabaseSyncService {
    static let shared = MacSupabaseSyncService()
    private init() {}

    private let base = "https://tdidckvdawyctcswoppi.supabase.co/rest/v1"
    private let anonKey = "sb_publishable_4HHk7Qa7gY-Qnoa8dbCa6Q_ZnebZgQJ"

    private var userId: String? { MacAuthService.shared.currentUserId }

    // MARK: - Fetch All

    func fetchAll(context: ModelContext) async {
        guard userId != nil else { return }
        async let r: Void = fetchReminders(context: context)
        async let e: Void = fetchCalendarEvents(context: context)
        async let j: Void = fetchJournalEntries(context: context)
        async let o: Void = fetchObjectives(context: context)
        async let f: Void = fetchFearObjectives(context: context)
        _ = await (r, e, j, o, f)
    }

    // MARK: - Reminders

    private struct SBReminder: Decodable {
        let id: String
        let title: String
        let notes: String?
        let due_date: String?
        let is_completed: Bool
        let priority: Int?
        let completed_at: String?
        let created_at: String
        let updated_at: String?
    }

    func fetchReminders(context: ModelContext) async {
        guard let userId = userId else { return }
        guard let url = URL(string: "\(base)/reminders?user_id=eq.\(userId)&order=created_at.desc") else { return }
        guard let rows = await get(url: url, type: [SBReminder].self) else { return }

        let existing = (try? context.fetch(FetchDescriptor<MacReminder>())) ?? []
        let existingIds = Set(existing.map { $0.id.uuidString })

        for row in rows {
            guard !existingIds.contains(row.id) else { continue }
            let r = MacReminder(title: row.title, notes: row.notes, priority: row.priority ?? 0)
            r.id = UUID(uuidString: row.id) ?? UUID()
            r.isCompleted = row.is_completed
            r.dueDate = parseDate(row.due_date)
            r.completedAt = parseDate(row.completed_at)
            r.createdAt = parseDate(row.created_at) ?? Date()
            context.insert(r)
        }
    }

    func saveReminder(_ reminder: MacReminder) {
        guard let userId = userId else { return }
        let body: [String: Any] = [
            "id": reminder.id.uuidString,
            "user_id": userId,
            "title": reminder.title,
            "notes": reminder.notes as Any,
            "due_date": reminder.dueDate?.iso8601 as Any,
            "is_completed": reminder.isCompleted,
            "priority": reminder.priority,
            "completed_at": reminder.completedAt?.iso8601 as Any,
            "updated_at": Date().iso8601,
        ]
        Task { await upsert(table: "reminders", body: body) }
    }

    func deleteReminder(id: UUID) {
        Task { await delete(table: "reminders", id: id.uuidString) }
    }

    // MARK: - Calendar Events

    private struct SBCalendarEvent: Decodable {
        let id: String
        let title: String
        let notes: String?
        let start_date: String
        let end_date: String?
        let location: String?
        let meeting_link: String?
        let source_type: String?
        let google_event_id: String?
        let created_at: String
        let updated_at: String?
    }

    func fetchCalendarEvents(context: ModelContext) async {
        guard let userId = userId else { return }
        let now = Date()
        let pastBound = Calendar.current.date(byAdding: .month, value: -2, to: now)!.iso8601
        let futureBound = Calendar.current.date(byAdding: .month, value: 3, to: now)!.iso8601
        guard let url = URL(string: "\(base)/calendar_events?user_id=eq.\(userId)&start_date=gte.\(pastBound)&start_date=lte.\(futureBound)&order=start_date.asc") else { return }
        guard let rows = await get(url: url, type: [SBCalendarEvent].self) else { return }

        let existing = (try? context.fetch(FetchDescriptor<MacEvent>())) ?? []
        let existingIds = Set(existing.map { $0.id.uuidString })

        for row in rows {
            guard !existingIds.contains(row.id) else { continue }
            guard let startDate = parseDate(row.start_date) else { continue }
            let e = MacEvent(title: row.title, date: startDate, endDate: parseDate(row.end_date))
            e.id = UUID(uuidString: row.id) ?? UUID()
            e.notes = row.notes
            e.location = row.location
            e.meetingLink = row.meeting_link
            if row.source_type == "google" || row.google_event_id != nil {
                e.calendarId = "google"
            }
            context.insert(e)
        }
    }

    func saveCalendarEvent(_ event: MacEvent) {
        guard let userId = userId, !event.isGoogleEvent else { return }
        let body: [String: Any] = [
            "id": event.id.uuidString,
            "user_id": userId,
            "title": event.title,
            "notes": event.notes as Any,
            "start_date": event.date.iso8601,
            "end_date": event.endDate?.iso8601 as Any,
            "location": event.location as Any,
            "meeting_link": event.meetingLink as Any,
            "source_type": "local",
            "updated_at": Date().iso8601,
        ]
        Task { await upsert(table: "calendar_events", body: body) }
    }

    func deleteCalendarEvent(id: UUID) {
        Task { await delete(table: "calendar_events", id: id.uuidString) }
    }

    // MARK: - Journal Entries

    private struct SBJournalEntry: Decodable {
        let id: String
        let content: String
        let mood: Int?
        let created_at: String
        let updated_at: String?
    }

    func fetchJournalEntries(context: ModelContext) async {
        guard let userId = userId else { return }
        guard let url = URL(string: "\(base)/journal_entries?user_id=eq.\(userId)&order=created_at.desc&limit=100") else { return }
        guard let rows = await get(url: url, type: [SBJournalEntry].self) else { return }

        let existing = (try? context.fetch(FetchDescriptor<MacJournalEntry>())) ?? []
        let existingIds = Set(existing.map { $0.id.uuidString })

        for row in rows {
            guard !existingIds.contains(row.id) else { continue }
            let e = MacJournalEntry(content: row.content, mood: row.mood ?? 3)
            e.id = UUID(uuidString: row.id) ?? UUID()
            e.createdAt = parseDate(row.created_at) ?? Date()
            context.insert(e)
        }
    }

    func saveJournalEntry(_ entry: MacJournalEntry) {
        guard let userId = userId else { return }
        let body: [String: Any] = [
            "id": entry.id.uuidString,
            "user_id": userId,
            "content": entry.content,
            "mood": entry.mood,
            "updated_at": Date().iso8601,
        ]
        Task { await upsert(table: "journal_entries", body: body) }
    }

    func deleteJournalEntry(id: UUID) {
        Task { await delete(table: "journal_entries", id: id.uuidString) }
    }

    func saveFocusSession(durationMinutes: Int) {
        guard let userId = userId else { return }
        let body: [String: Any] = [
            "id": UUID().uuidString,
            "user_id": userId,
            "duration_minutes": durationMinutes,
            "completed_at": Date().iso8601,
        ]
        Task { await upsert(table: "focus_sessions", body: body) }
    }

    // MARK: - Objectives

    private struct SBObjective: Decodable {
        let id: String
        let title: String
        let description: String?
        let category: String?
        let priority: String?
        let status: String?
        let target_date: String?
        let completed_date: String?
        let created_at: String
        let updated_at: String?
    }

    private struct SBKeyResult: Decodable {
        let id: String
        let objective_id: String
        let title: String
        let current_value: Double?
        let target_value: Double?
        let unit: String?
        let is_completed: Bool?
        let created_at: String
    }

    func fetchObjectives(context: ModelContext) async {
        guard let userId = userId else { return }
        guard let url = URL(string: "\(base)/objectives?user_id=eq.\(userId)&order=created_at.desc") else { return }
        guard let rows = await get(url: url, type: [SBObjective].self) else { return }

        let existing = (try? context.fetch(FetchDescriptor<MacObjective>())) ?? []
        let existingIds = Set(existing.map { $0.id.uuidString })

        for row in rows {
            guard !existingIds.contains(row.id) else { continue }
            let obj = MacObjective(title: row.title)
            obj.id = UUID(uuidString: row.id) ?? UUID()
            obj.objectiveDescription = row.description ?? ""
            obj.category = row.category ?? "personal"
            obj.priority = row.priority ?? "medium"
            obj.status = row.status ?? "notStarted"
            obj.targetDate = parseDate(row.target_date)
            obj.completedDate = parseDate(row.completed_date)
            obj.createdAt = parseDate(row.created_at) ?? Date()
            obj.updatedAt = parseDate(row.updated_at) ?? Date()
            context.insert(obj)

            // Fetch key results for this objective
            await fetchKeyResults(for: obj, context: context)
        }
    }

    private func fetchKeyResults(for objective: MacObjective, context: ModelContext) async {
        guard let url = URL(string: "\(base)/key_results?objective_id=eq.\(objective.id.uuidString)&order=created_at.asc") else { return }
        guard let rows = await get(url: url, type: [SBKeyResult].self) else { return }

        var krs: [MacKeyResult] = []
        for row in rows {
            let kr = MacKeyResult(title: row.title)
            kr.id = UUID(uuidString: row.id) ?? UUID()
            kr.currentValue = row.current_value ?? 0
            kr.targetValue = row.target_value ?? 100
            kr.unit = row.unit ?? "%"
            kr.isCompleted = row.is_completed ?? false
            kr.createdAt = parseDate(row.created_at) ?? Date()
            context.insert(kr)
            krs.append(kr)
        }
        if !krs.isEmpty {
            objective.keyResults = krs
        }
    }

    func saveObjective(_ obj: MacObjective) {
        guard let userId = userId else { return }
        let body: [String: Any] = [
            "id": obj.id.uuidString,
            "user_id": userId,
            "title": obj.title,
            "description": obj.objectiveDescription,
            "category": obj.category,
            "priority": obj.priority,
            "status": obj.status,
            "target_date": obj.targetDate?.iso8601 as Any,
            "completed_date": obj.completedDate?.iso8601 as Any,
            "updated_at": Date().iso8601,
        ]
        Task {
            await upsert(table: "objectives", body: body)
            // Upsert key results
            if let krs = obj.keyResults {
                for kr in krs {
                    let krBody: [String: Any] = [
                        "id": kr.id.uuidString,
                        "objective_id": obj.id.uuidString,
                        "title": kr.title,
                        "current_value": kr.currentValue,
                        "target_value": kr.targetValue,
                        "unit": kr.unit,
                        "is_completed": kr.isCompleted,
                    ]
                    await upsert(table: "key_results", body: krBody)
                }
            }
        }
    }

    func deleteObjective(id: UUID) {
        Task {
            await delete(table: "key_results", column: "objective_id", value: id.uuidString)
            await delete(table: "objectives", id: id.uuidString)
        }
    }

    // MARK: - Fear Objectives

    private struct SBFearObjective: Decodable {
        let id: String
        let fear: String
        let prevention: String?
        let repair: String?
        let status: String?
        let created_at: String
        let updated_at: String?
    }

    private struct SBFearActionStep: Decodable {
        let id: String
        let fear_objective_id: String
        let title: String
        let is_completed: Bool?
        let created_at: String
    }

    func fetchFearObjectives(context: ModelContext) async {
        guard let userId = userId else { return }
        guard let url = URL(string: "\(base)/fear_objectives?user_id=eq.\(userId)&order=created_at.desc") else { return }
        guard let rows = await get(url: url, type: [SBFearObjective].self) else { return }

        let existing = (try? context.fetch(FetchDescriptor<MacFearObjective>())) ?? []
        let existingIds = Set(existing.map { $0.id.uuidString })

        for row in rows {
            guard !existingIds.contains(row.id) else { continue }
            let fear = MacFearObjective(fear: row.fear)
            fear.id = UUID(uuidString: row.id) ?? UUID()
            fear.preventWhat = row.prevention ?? ""
            fear.repairWhat = row.repair ?? ""
            fear.status = row.status ?? "identified"
            fear.createdAt = parseDate(row.created_at) ?? Date()
            fear.updatedAt = parseDate(row.updated_at) ?? Date()
            context.insert(fear)

            await fetchFearActionSteps(for: fear, context: context)
        }
    }

    private func fetchFearActionSteps(for fear: MacFearObjective, context: ModelContext) async {
        guard let url = URL(string: "\(base)/fear_action_steps?fear_objective_id=eq.\(fear.id.uuidString)&order=created_at.asc") else { return }
        guard let rows = await get(url: url, type: [SBFearActionStep].self) else { return }

        var steps: [MacFearActionStep] = []
        for row in rows {
            let step = MacFearActionStep(title: row.title)
            step.id = UUID(uuidString: row.id) ?? UUID()
            step.isCompleted = row.is_completed ?? false
            step.createdAt = parseDate(row.created_at) ?? Date()
            context.insert(step)
            steps.append(step)
        }
        if !steps.isEmpty {
            fear.actionSteps = steps
        }
    }

    func saveFearObjective(_ fear: MacFearObjective) {
        guard let userId = userId else { return }
        let body: [String: Any] = [
            "id": fear.id.uuidString,
            "user_id": userId,
            "fear": fear.fear,
            "prevention": fear.preventWhat,
            "repair": fear.repairWhat,
            "status": fear.status,
            "updated_at": Date().iso8601,
        ]
        Task {
            await upsert(table: "fear_objectives", body: body)
            if let steps = fear.actionSteps {
                for step in steps {
                    let stepBody: [String: Any] = [
                        "id": step.id.uuidString,
                        "fear_objective_id": fear.id.uuidString,
                        "title": step.title,
                        "is_completed": step.isCompleted,
                    ]
                    await upsert(table: "fear_action_steps", body: stepBody)
                }
            }
        }
    }

    func deleteFearObjective(id: UUID) {
        Task {
            await delete(table: "fear_action_steps", column: "fear_objective_id", value: id.uuidString)
            await delete(table: "fear_objectives", id: id.uuidString)
        }
    }

    // MARK: - HTTP Helpers

    private func get<T: Decodable>(url: URL, type: T.Type) async -> T? {
        var request = URLRequest(url: url)
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let userId = userId else { return nil }
        request.setValue("Bearer \(userId)", forHTTPHeaderField: "Authorization")

        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func upsert(table: String, body: [String: Any]) async {
        guard let url = URL(string: "\(base)/\(table)") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("resolution=merge-duplicates", forHTTPHeaderField: "Prefer")
        if let userId = userId {
            request.setValue("Bearer \(userId)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        _ = try? await URLSession.shared.data(for: request)
    }

    private func delete(table: String, id: String) async {
        await delete(table: table, column: "id", value: id)
    }

    private func delete(table: String, column: String, value: String) async {
        guard let url = URL(string: "\(base)/\(table)?\(column)=eq.\(value)") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let userId = userId {
            request.setValue("Bearer \(userId)", forHTTPHeaderField: "Authorization")
        }
        _ = try? await URLSession.shared.data(for: request)
    }

    // MARK: - Date Helpers

    private let iso8601Formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private func parseDate(_ string: String?) -> Date? {
        guard let string = string else { return nil }
        return iso8601Formatter.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }
}

extension Date {
    var iso8601: String {
        ISO8601DateFormatter().string(from: self)
    }
}
