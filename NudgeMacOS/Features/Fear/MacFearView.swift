import SwiftUI
import SwiftData

// MARK: - Main Fear-Setting View

struct MacFearView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacFearObjective.createdAt, order: .reverse) private var fears: [MacFearObjective]

    @State private var selectedFear: MacFearObjective?
    @State private var showAdd = false

    var body: some View {
        HSplitView {
            // Left: list panel
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("Fear-Setting")
                        .font(NudgeFont.headline())
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(Color.nudgePrimary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Divider()

                if fears.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.nudgeTertiary)
                        Text("No fears defined yet")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                        Text("Define your fears to overcome them")
                            .font(NudgeFont.callout())
                            .foregroundStyle(Color.nudgeTertiary)
                            .multilineTextAlignment(.center)
                        Button("Add Fear") { showAdd = true }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.nudgePrimary)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(selection: $selectedFear) {
                        ForEach(fears) { fear in
                            FearRow(fear: fear)
                                .tag(fear)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        if selectedFear?.id == fear.id { selectedFear = nil }
                                        deleteFear(fear)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listStyle(.inset)
                }
            }
            .frame(minWidth: 240, maxWidth: 320)
            .background(Color.nudgeBackground)

            // Right: detail panel
            if let fear = selectedFear {
                FearDetailView(fear: fear, onDelete: {
                    selectedFear = nil
                    deleteFear(fear)
                })
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.nudgeTertiary)
                    Text("Select a fear to work through it")
                        .font(NudgeFont.body())
                        .foregroundStyle(Color.nudgeSecondary)
                    Button("New Fear") { showAdd = true }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.nudgePrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.nudgeBackground)
            }
        }
        .navigationTitle("Fear-Setting")
        .sheet(isPresented: $showAdd) {
            AddFearSheet()
        }
    }

    private func deleteFear(_ fear: MacFearObjective) {
        MacSupabaseSyncService.shared.deleteFearObjective(id: fear.id)
        modelContext.delete(fear)
    }
}

// MARK: - Fear Row

struct FearRow: View {
    let fear: MacFearObjective

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor(fear.status))
                    .frame(width: 8, height: 8)
                Text(fear.fear)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Text(statusLabel(fear.status))
                    .font(NudgeFont.caption())
                    .foregroundStyle(statusColor(fear.status))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor(fear.status).opacity(0.15))
                    .clipShape(Capsule())
            }

            if fear.totalStepCount > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "checklist")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.nudgeTertiary)
                    Text("\(fear.completedStepCount)/\(fear.totalStepCount) steps")
                        .font(NudgeFont.caption())
                        .foregroundStyle(Color.nudgeTertiary)
                    ProgressView(value: Double(fear.completedStepCount), total: Double(max(fear.totalStepCount, 1)))
                        .tint(Color.nudgePrimary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ status: String) -> Color {
        switch status {
        case "identified": return .orange
        case "inProgress": return Color.nudgePrimary
        case "resolved": return .green
        case "dismissed": return Color.nudgeTertiary
        default: return Color.nudgeTertiary
        }
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "identified": return "Identified"
        case "inProgress": return "In Progress"
        case "resolved": return "Resolved"
        case "dismissed": return "Dismissed"
        default: return status
        }
    }
}

// MARK: - Fear Detail View

struct FearDetailView: View {
    @Bindable var fear: MacFearObjective
    @Environment(\.modelContext) private var modelContext
    let onDelete: () -> Void

    @State private var newStepTitle = ""
    @State private var showAddStep = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Fear-Setting Analysis")
                            .font(NudgeFont.headline())
                            .foregroundStyle(Color.nudgeSecondary)
                        Text("Work through your fears step by step")
                            .font(NudgeFont.callout())
                            .foregroundStyle(Color.nudgeTertiary)
                    }
                    Spacer()
                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Delete Fear")
                }

                // Fear fields
                VStack(alignment: .leading, spacing: 16) {
                    FearFieldSection(
                        label: "What is your fear?",
                        icon: "exclamationmark.triangle",
                        iconColor: .orange,
                        text: $fear.fear,
                        placeholder: "Describe the fear...",
                        onChange: { save() }
                    )

                    Divider()

                    FearFieldSection(
                        label: "What could you do to prevent it?",
                        icon: "shield",
                        iconColor: Color.nudgePrimary,
                        text: $fear.preventWhat,
                        placeholder: "List preventive actions...",
                        onChange: { save() }
                    )

                    Divider()

                    FearFieldSection(
                        label: "What could you do to repair it?",
                        icon: "bandage",
                        iconColor: .green,
                        text: $fear.repairWhat,
                        placeholder: "If the worst happens, how would you recover?",
                        onChange: { save() }
                    )
                }
                .padding(16)
                .nudgeCard()

                // Status
                HStack {
                    Text("Status")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)
                    Spacer()
                    Picker("Status", selection: $fear.status) {
                        Text("Identified").tag("identified")
                        Text("In Progress").tag("inProgress")
                        Text("Resolved").tag("resolved")
                        Text("Dismissed").tag("dismissed")
                    }
                    .pickerStyle(.menu)
                    .onChange(of: fear.status) { _, _ in save() }
                }
                .padding(12)
                .nudgeCard()

                // Action Steps
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Action Steps")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)
                        if fear.totalStepCount > 0 {
                            Text("\(fear.completedStepCount)/\(fear.totalStepCount)")
                                .font(NudgeFont.caption())
                                .foregroundStyle(Color.nudgeTertiary)
                        }
                        Spacer()
                        Button {
                            showAddStep = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Color.nudgePrimary)
                        }
                        .buttonStyle(.plain)
                    }

                    if let steps = fear.actionSteps, !steps.isEmpty {
                        VStack(spacing: 6) {
                            ForEach(steps) { step in
                                FearActionStepRow(step: step, onDelete: {
                                    deleteStep(step)
                                })
                            }
                        }
                    } else {
                        Text("Add action steps to tackle this fear.")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeTertiary)
                            .padding(.vertical, 6)
                    }

                    if showAddStep {
                        HStack(spacing: 8) {
                            TextField("Action step...", text: $newStepTitle)
                                .textFieldStyle(.roundedBorder)
                                .onSubmit { addStep() }
                            Button("Add") { addStep() }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.nudgePrimary)
                                .disabled(newStepTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            Button("Cancel") {
                                showAddStep = false
                                newStepTitle = ""
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color.nudgeSecondary)
                        }
                    }
                }
                .padding(16)
                .nudgeCard()
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
    }

    private func save() {
        fear.updatedAt = Date()
        MacSupabaseSyncService.shared.saveFearObjective(fear)
    }

    private func addStep() {
        let trimmed = newStepTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let step = MacFearActionStep(title: trimmed)
        modelContext.insert(step)
        if fear.actionSteps == nil {
            fear.actionSteps = [step]
        } else {
            fear.actionSteps?.append(step)
        }
        newStepTitle = ""
        showAddStep = false
        save()
    }

    private func deleteStep(_ step: MacFearActionStep) {
        fear.actionSteps?.removeAll { $0.id == step.id }
        modelContext.delete(step)
        save()
    }
}

// MARK: - Fear Field Section

struct FearFieldSection: View {
    let label: String
    let icon: String
    let iconColor: Color
    @Binding var text: String
    let placeholder: String
    let onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundStyle(iconColor)
                Text(label)
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
            }
            TextField(placeholder, text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .font(NudgeFont.body())
                .foregroundStyle(.white)
                .lineLimit(2...5)
                .onChange(of: text) { _, _ in onChange() }
        }
    }
}

// MARK: - Fear Action Step Row

struct FearActionStepRow: View {
    @Bindable var step: MacFearActionStep
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button {
                step.isCompleted.toggle()
            } label: {
                Image(systemName: step.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(step.isCompleted ? .green : Color.nudgeTertiary)
            }
            .buttonStyle(.plain)

            Text(step.title)
                .font(NudgeFont.body())
                .foregroundStyle(step.isCompleted ? Color.nudgeTertiary : .white)
                .strikethrough(step.isCompleted)

            Spacer()

            Button(action: onDelete) {
                Image(systemName: "minus.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.nudgeTertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(8)
        .background(Color.nudgeBackground)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.nudgeBorder, lineWidth: 1)
        )
    }
}

// MARK: - Add Fear Sheet

struct AddFearSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var fearText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Define a Fear")
                .font(NudgeFont.title())
                .foregroundStyle(.white)

            Text("Name your fear. Writing it down is the first step to overcoming it.")
                .font(NudgeFont.body())
                .foregroundStyle(Color.nudgeSecondary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Your Fear")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                TextField("e.g., Starting a business and failing...", text: $fearText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...4)
                    .onSubmit { if !fearText.isEmpty { save() } }
            }

            Spacer()

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Spacer()
                Button("Create") { save() }
                    .keyboardShortcut(.return, modifiers: [])
                    .buttonStyle(.borderedProminent)
                    .tint(Color.nudgePrimary)
                    .disabled(fearText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440, height: 280)
        .background(Color.nudgeBackground)
    }

    private func save() {
        let trimmed = fearText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let fear = MacFearObjective(fear: trimmed)
        modelContext.insert(fear)
        MacSupabaseSyncService.shared.saveFearObjective(fear)
        dismiss()
    }
}
