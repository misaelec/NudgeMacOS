import SwiftUI
import SwiftData

// MARK: - MenuBar Popover View

struct MenuBarView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<MacEvent> { _ in true },
        sort: \MacEvent.date, order: .forward
    ) private var allEvents: [MacEvent]
    @Query(
        filter: #Predicate<MacReminder> { !$0.isCompleted },
        sort: \MacReminder.dueDate, order: .forward
    ) private var pendingReminders: [MacReminder]

    @State private var quickAddText = ""

    private var todayEvents: [MacEvent] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return Array(allEvents.filter { $0.date >= start && $0.date < end }.prefix(5))
    }

    private var upcomingReminders: [MacReminder] {
        Array(pendingReminders.prefix(5))
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "Good morning" }
        if hour < 17 { return "Good afternoon" }
        return "Good evening"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 2) {
                Text(greetingText)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                HStack(spacing: 6) {
                    Text(Date(), style: .date)
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    Text("•")
                        .foregroundStyle(Color.nudgeTertiary)
                    Text(Date(), style: .time)
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.nudgeSurface)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Today section
                    MenuBarSection(title: "TODAY", count: todayEvents.count) {
                        if todayEvents.isEmpty {
                            MenuBarEmptyRow(text: "No events today")
                        } else {
                            ForEach(todayEvents) { event in
                                MenuBarEventRow(event: event)
                                if event.id != todayEvents.last?.id {
                                    Divider().padding(.leading, 14)
                                }
                            }
                        }
                    }

                    Divider()

                    // Pending reminders section
                    MenuBarSection(title: "PENDING", count: upcomingReminders.count) {
                        if upcomingReminders.isEmpty {
                            MenuBarEmptyRow(text: "All caught up!")
                        } else {
                            ForEach(upcomingReminders) { reminder in
                                MenuBarReminderRow(reminder: reminder)
                                if reminder.id != upcomingReminders.last?.id {
                                    Divider().padding(.leading, 14)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 280)

            Divider()

            // Quick add
            HStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.nudgePrimary)
                TextField("Quick add reminder...", text: $quickAddText)
                    .font(NudgeFont.body())
                    .textFieldStyle(.plain)
                    .foregroundStyle(.white)
                    .onSubmit { submitQuickAdd() }
                if !quickAddText.isEmpty {
                    Button {
                        submitQuickAdd()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Color.nudgePrimary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.nudgeSurface)

            Divider()

            // Open Nudge button
            Button {
                openMainWindow()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12))
                    Text("Open Nudge")
                        .font(NudgeFont.callout())
                }
                .foregroundStyle(Color.nudgePrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .background(Color.nudgeSurface)
        }
        .frame(width: 300)
        .background(Color.nudgeBackground)
    }

    private func submitQuickAdd() {
        let trimmed = quickAddText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let reminder = MacReminder(title: trimmed)
        modelContext.insert(reminder)
        MacSupabaseSyncService.shared.saveReminder(reminder)
        MacNotificationService.shared.scheduleReminderNotification(reminder)
        quickAddText = ""
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows {
            if window.title == "Nudge" || window.contentViewController != nil {
                window.makeKeyAndOrderFront(nil)
                break
            }
        }
    }
}

// MARK: - MenuBar Section

struct MenuBarSection<Content: View>: View {
    let title: String
    let count: Int
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.nudgeTertiary)
                Spacer()
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.nudgePrimary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.nudgePrimary.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 4)

            content
        }
    }
}

// MARK: - MenuBar Event Row

struct MenuBarEventRow: View {
    let event: MacEvent

    var body: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(Color.nudgePrimary)
                .frame(width: 3)
                .clipShape(Capsule())

            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(event.date, style: .time)
                    .font(NudgeFont.caption())
                    .foregroundStyle(Color.nudgeTertiary)
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }
}

// MARK: - MenuBar Reminder Row

struct MenuBarReminderRow: View {
    let reminder: MacReminder

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .stroke(Color.nudgePrimary, lineWidth: 1.5)
                .frame(width: 12, height: 12)

            Text(reminder.title)
                .font(NudgeFont.body())
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer()

            if let due = reminder.dueDate {
                Text(due, style: .date)
                    .font(NudgeFont.caption())
                    .foregroundStyle(due < Date() ? .red : Color.nudgeTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }
}

// MARK: - MenuBar Empty Row

struct MenuBarEmptyRow: View {
    let text: String

    var body: some View {
        Text(text)
            .font(NudgeFont.callout())
            .foregroundStyle(Color.nudgeTertiary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
    }
}
