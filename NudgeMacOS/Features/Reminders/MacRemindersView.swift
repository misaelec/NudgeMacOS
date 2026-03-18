import SwiftUI
import SwiftData

struct MacRemindersView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacReminder.createdAt, order: .reverse) private var reminders: [MacReminder]

    @State private var showAdd = false
    @State private var filterCompleted = false
    @State private var searchText = ""

    private var filtered: [MacReminder] {
        reminders
            .filter { filterCompleted ? $0.isCompleted : !$0.isCompleted }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        HSplitView {
            // List panel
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
    }

    private func deleteReminder(_ reminder: MacReminder) {
        MacSupabaseSyncService.shared.deleteReminder(id: reminder.id)
        modelContext.delete(reminder)
    }
}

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
