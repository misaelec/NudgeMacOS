import SwiftUI
import SwiftData

struct MacAddReminderView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date()
    @State private var priority = 0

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
        .frame(width: 420, height: 380)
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
        modelContext.insert(reminder)
        MacSupabaseSyncService.shared.saveReminder(reminder)
        dismiss()
    }
}
