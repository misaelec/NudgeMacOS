import SwiftUI
import SwiftData

struct DashboardView: View {
    @EnvironmentObject private var authService: MacAuthService
    @Query(filter: #Predicate<MacReminder> { !$0.isCompleted }) private var pendingReminders: [MacReminder]
    @Query(filter: #Predicate<MacReminder> { $0.isCompleted }) private var completedReminders: [MacReminder]
    @Query private var focusSessions: [MacFocusSession]
    @Query private var journalEntries: [MacJournalEntry]

    private var totalFocusMinutes: Int {
        focusSessions.reduce(0) { $0 + $1.durationMinutes }
    }

    private var thisWeekSessions: Int {
        let weekAgo = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: Date())!
        return focusSessions.filter { $0.completedAt >= weekAgo }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting)
                        .font(NudgeFont.largeTitle())
                        .foregroundStyle(.white)
                    Text(Date(), style: .date)
                        .font(NudgeFont.body())
                        .foregroundStyle(Color.nudgeSecondary)
                }

                // Stats grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCard(title: "Pending", value: "\(pendingReminders.count)", icon: "checklist", color: .nudgePrimary)
                    StatCard(title: "Completed", value: "\(completedReminders.count)", icon: "checkmark.circle", color: .green)
                    StatCard(title: "Focus (h)", value: String(format: "%.1f", Double(totalFocusMinutes) / 60), icon: "timer", color: .nudgeAccent)
                    StatCard(title: "Journal", value: "\(journalEntries.count)", icon: "book.pages", color: Color(red: 0.6, green: 0.4, blue: 0.9))
                }

                // Today's reminders
                if !pendingReminders.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Upcoming Reminders")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)

                        VStack(spacing: 6) {
                            ForEach(Array(pendingReminders.prefix(5))) { reminder in
                                DashReminderRow(reminder: reminder)
                            }
                        }
                        .nudgeCard()
                    }
                }

                // Recent journal
                if !journalEntries.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recent Journal")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)

                        if let latest = journalEntries.first {
                            HStack(spacing: 12) {
                                Text(latest.moodEmoji)
                                    .font(.system(size: 28))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(latest.createdAt, style: .date)
                                        .font(NudgeFont.callout())
                                        .foregroundStyle(Color.nudgeTertiary)
                                    Text(latest.content)
                                        .font(NudgeFont.body())
                                        .foregroundStyle(Color.nudgeSecondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                            }
                            .padding(14)
                            .nudgeCard()
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
        .navigationTitle("Dashboard")
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let name = authService.currentUserName?.components(separatedBy: " ").first ?? "there"
        if hour < 12 { return "Good morning, \(name)" }
        if hour < 17 { return "Good afternoon, \(name)" }
        return "Good evening, \(name)"
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                Spacer()
            }
            Text(value)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)
            Text(title)
                .font(NudgeFont.callout())
                .foregroundStyle(Color.nudgeTertiary)
        }
        .padding(16)
        .nudgeCard()
    }
}

struct DashReminderRow: View {
    let reminder: MacReminder

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .stroke(Color.nudgePrimary, lineWidth: 1.5)
                .frame(width: 16, height: 16)
            Text(reminder.title)
                .font(NudgeFont.body())
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer()
            if let due = reminder.dueDate {
                Text(due, style: .date)
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

