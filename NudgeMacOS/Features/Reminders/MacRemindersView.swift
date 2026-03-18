import SwiftUI
import SwiftData

struct MacRemindersView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacReminder.createdAt, order: .reverse) private var reminders: [MacReminder]
    @Query(sort: \MacTag.name, order: .forward) private var allTags: [MacTag]

    @State private var showAdd = false
    @State private var filterCompleted = false
    @State private var searchText = ""
    @State private var selectedTagId: UUID? = nil

    private var pendingReminders: [MacReminder] {
        reminders.filter { !$0.isCompleted }
    }

    private var filtered: [MacReminder] {
        var result = reminders
            .filter { filterCompleted ? $0.isCompleted : !$0.isCompleted }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) }

        if let tagId = selectedTagId {
            result = result.filter { reminder in
                reminder.tags?.contains(where: { $0.id == tagId }) ?? false
            }
        }
        return result
    }

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                // Toolbar
                HStack(spacing: 8) {
                    TextField("Search reminders...", text: $searchText)
                        .textFieldStyle(.roundedBorder)

                    Picker("", selection: $filterCompleted) {
                        Text("Active").tag(false)
                        Text("Done").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 130)

                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(12)

                // Tag filter chips
                if !allTags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            TagChip(label: "All", color: Color.nudgePrimary, isSelected: selectedTagId == nil) {
                                selectedTagId = nil
                            }
                            ForEach(allTags) { tag in
                                TagChip(
                                    label: tag.name,
                                    color: Color(hex: tag.colorHex),
                                    isSelected: selectedTagId == tag.id
                                ) {
                                    selectedTagId = selectedTagId == tag.id ? nil : tag.id
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }

                    Divider()
                }

                Divider()

                if filtered.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "checklist")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.nudgeTertiary)
                        Text(filterCompleted ? "No completed reminders" : "All done!")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(filtered) { reminder in
                            ReminderRow(reminder: reminder) {
                                toggleReminder(reminder)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    deleteReminder(reminder)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.inset)
                }
            }
            .background(Color.nudgeBackground)
            .navigationTitle("Reminders")
            .onAppear {
                updateDockBadge()
            }
            .onChange(of: pendingReminders.count) { _, _ in
                updateDockBadge()
            }
        }
        .sheet(isPresented: $showAdd) {
            MacAddReminderView()
        }
    }

    private func toggleReminder(_ reminder: MacReminder) {
        reminder.isCompleted.toggle()
        reminder.completedAt = reminder.isCompleted ? Date() : nil
        reminder.updatedAt = Date()
        MacSupabaseSyncService.shared.saveReminder(reminder)

        if reminder.isCompleted {
            MacNotificationService.shared.cancelReminderNotification(reminder)
        } else {
            MacNotificationService.shared.scheduleReminderNotification(reminder)
        }
        updateDockBadge()
    }

    private func deleteReminder(_ reminder: MacReminder) {
        MacNotificationService.shared.cancelReminderNotification(reminder)
        MacSupabaseSyncService.shared.deleteReminder(id: reminder.id)
        modelContext.delete(reminder)
        updateDockBadge()
    }

    private func updateDockBadge() {
        let count = pendingReminders.count
        AppDelegate.shared?.updateDockBadge(count: count)
    }
}

// MARK: - Tag Chip

struct TagChip: View {
    let label: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(NudgeFont.caption())
                .foregroundStyle(isSelected ? .white : color)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(isSelected ? color : color.opacity(0.15))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Reminder Row

struct ReminderRow: View {
    let reminder: MacReminder
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: reminder.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(reminder.isCompleted ? Color.nudgePrimary : Color.nudgeTertiary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .font(NudgeFont.body())
                    .foregroundStyle(reminder.isCompleted ? Color.nudgeTertiary : .white)
                    .strikethrough(reminder.isCompleted)

                if let notes = reminder.notes, !notes.isEmpty {
                    Text(notes)
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeTertiary)
                        .lineLimit(1)
                }

                if let due = reminder.dueDate {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 10))
                        Text(due, style: .date)
                            .font(NudgeFont.caption())
                    }
                    .foregroundStyle(due < Date() && !reminder.isCompleted ? .red : Color.nudgeTertiary)
                }

                // Tags row
                if let tags = reminder.tags, !tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(tags) { tag in
                            Text(tag.name)
                                .font(.system(size: 9))
                                .foregroundStyle(Color(hex: tag.colorHex))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color(hex: tag.colorHex).opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            Spacer()

            if reminder.priority > 0 {
                priorityBadge(reminder.priority)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func priorityBadge(_ priority: Int) -> some View {
        let color: Color = priority == 3 ? .red : priority == 2 ? .orange : .blue
        Text(priority == 3 ? "High" : priority == 2 ? "Med" : "Low")
            .font(NudgeFont.caption())
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .clipShape(Capsule())
    }
}
