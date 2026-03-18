import SwiftUI
import SwiftData

struct MacAddEventView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var initialDate: Date = Date()

    @State private var title = ""
    @State private var notes = ""
    @State private var eventDate = Date()
    @State private var hasEndDate = false
    @State private var endDate = Date()
    @State private var location = ""
    @State private var meetingLink = ""
    @State private var hasSystemAlarm = false
    @State private var systemAlarmOffset = 0
    @State private var hasInitialized = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("New Event")
                    .font(NudgeFont.title())
                    .foregroundStyle(.white)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Title")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    TextField("Event title...", text: $title)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { if !title.isEmpty { save() } }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Notes")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    TextField("Optional notes...", text: $notes, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(2...4)
                }

                HStack {
                    Text("Start")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    Spacer()
                    DatePicker("", selection: $eventDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }

                HStack {
                    Toggle("End time", isOn: $hasEndDate)
                        .font(NudgeFont.body())
                        .foregroundStyle(.white)
                    if hasEndDate {
                        Spacer()
                        DatePicker("", selection: $endDate, in: eventDate..., displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Location")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    TextField("Optional location...", text: $location)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Meeting Link")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    TextField("https://...", text: $meetingLink)
                        .textFieldStyle(.roundedBorder)
                }

                MacSystemAlarmSection(
                    hasSystemAlarm: $hasSystemAlarm,
                    systemAlarmOffset: $systemAlarmOffset
                )

                Spacer(minLength: 12)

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
        }
        .frame(width: 460)
        .frame(minHeight: 520, maxHeight: 620)
        .background(Color.nudgeBackground)
        .onAppear {
            if !hasInitialized {
                eventDate = initialDate
                endDate = Calendar.current.date(byAdding: .hour, value: 1, to: initialDate) ?? initialDate
                hasInitialized = true
            }
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let event = MacEvent(title: trimmed, date: eventDate, endDate: hasEndDate ? endDate : nil)
        event.notes = notes.isEmpty ? nil : notes
        event.location = location.isEmpty ? nil : location
        event.meetingLink = meetingLink.isEmpty ? nil : meetingLink
        event.hasSystemAlarm = hasSystemAlarm
        event.systemAlarmOffset = systemAlarmOffset

        modelContext.insert(event)
        MacSupabaseSyncService.shared.saveCalendarEvent(event)

        if hasSystemAlarm {
            Task {
                await MacAlarmService.shared.updateAlarm(for: event)
            }
        }

        dismiss()
    }
}

struct MacEditEventView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var event: MacEvent
    @State private var showDeleteConfirm = false
    @State private var hasSystemAlarm: Bool = false
    @State private var systemAlarmOffset: Int = 0

    init(event: MacEvent) {
        self.event = event
        _hasSystemAlarm = State(initialValue: event.hasSystemAlarm)
        _systemAlarmOffset = State(initialValue: event.systemAlarmOffset)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Edit Event")
                    .font(NudgeFont.title())
                    .foregroundStyle(.white)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Title")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    TextField("", text: $event.title)
                        .textFieldStyle(.roundedBorder)
                        .disabled(event.isGoogleEvent)
                }

                HStack {
                    Text("Start")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    Spacer()
                    DatePicker("", selection: $event.date, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .disabled(event.isGoogleEvent)
                }

                if event.isGoogleEvent {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 12))
                        Text("Google Calendar event — edit in Google Calendar")
                            .font(NudgeFont.callout())
                    }
                    .foregroundStyle(Color.nudgeTertiary)
                } else {
                    MacSystemAlarmSection(
                        hasSystemAlarm: $hasSystemAlarm,
                        systemAlarmOffset: $systemAlarmOffset
                    )
                }

                Spacer(minLength: 12)

                HStack {
                    if !event.isGoogleEvent {
                        Button("Delete", role: .destructive) {
                            showDeleteConfirm = true
                        }
                        .foregroundStyle(.red)
                    }
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .keyboardShortcut(.escape, modifiers: [])
                    if !event.isGoogleEvent {
                        Button("Save") { saveEvent() }
                            .keyboardShortcut(.return, modifiers: [])
                            .buttonStyle(.borderedProminent)
                            .tint(Color.nudgePrimary)
                            .disabled(event.title.isEmpty)
                    }
                }
            }
            .padding(24)
        }
        .frame(width: 420)
        .frame(minHeight: 380, maxHeight: 540)
        .background(Color.nudgeBackground)
        .confirmationDialog("Delete \"\(event.title)\"?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                MacAlarmService.shared.cancelAlarmForEvent(event)
                MacSupabaseSyncService.shared.deleteCalendarEvent(id: event.id)
                modelContext.delete(event)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func saveEvent() {
        event.hasSystemAlarm = hasSystemAlarm
        event.systemAlarmOffset = systemAlarmOffset
        event.updatedAt = Date()

        Task {
            await MacAlarmService.shared.updateAlarm(for: event)
        }

        MacSupabaseSyncService.shared.saveCalendarEvent(event)
        dismiss()
    }
}
