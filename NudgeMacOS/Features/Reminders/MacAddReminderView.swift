import SwiftUI
import SwiftData

struct MacAddReminderView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MacTag.name, order: .forward) private var allTags: [MacTag]

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date()
    @State private var priority = 0
    @State private var selectedTagIds: Set<UUID> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("New Reminder")
                .font(NudgeFont.title())
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 6) {
                Text("Title")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                TextField("Reminder title...", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { if !title.isEmpty { save() } }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Notes")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                TextField("Optional notes...", text: $notes, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(3...6)
            }

            HStack {
                Text("Priority")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                Spacer()
                Picker("Priority", selection: $priority) {
                    Text("None").tag(0)
                    Text("Low").tag(1)
                    Text("Medium").tag(2)
                    Text("High").tag(3)
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
            }

            HStack {
                Toggle("Due date", isOn: $hasDueDate)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                if hasDueDate {
                    Spacer()
                    DatePicker("", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }
            }

            // Tags section
            if !allTags.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tags")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(allTags) { tag in
                                let isSelected = selectedTagIds.contains(tag.id)
                                Button {
                                    if isSelected {
                                        selectedTagIds.remove(tag.id)
                                    } else {
                                        selectedTagIds.insert(tag.id)
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 9, weight: .bold))
                                        }
                                        Text(tag.name)
                                            .font(NudgeFont.caption())
                                    }
                                    .foregroundStyle(isSelected ? .white : Color(hex: tag.colorHex))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(isSelected ? Color(hex: tag.colorHex) : Color(hex: tag.colorHex).opacity(0.15))
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            Spacer()

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Spacer()
                Button("Save") { save() }
                    .keyboardShortcut(.return, modifiers: [])
                    .buttonStyle(.borderedProminent)
                    .tint(Color.nudgePrimary)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 420, height: allTags.isEmpty ? 380 : 440)
        .background(Color.nudgeBackground)
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let reminder = MacReminder(
            title: trimmed,
            notes: notes.isEmpty ? nil : notes,
            dueDate: hasDueDate ? dueDate : nil,
            priority: priority
        )

        // Assign selected tags
        if !selectedTagIds.isEmpty {
            let selectedTags = allTags.filter { selectedTagIds.contains($0.id) }
            reminder.tags = selectedTags
        }

        modelContext.insert(reminder)
        MacSupabaseSyncService.shared.saveReminder(reminder)
        MacNotificationService.shared.scheduleReminderNotification(reminder)
        dismiss()
    }
}
