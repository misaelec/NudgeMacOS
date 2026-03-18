import SwiftUI
import SwiftData

// MARK: - Main Objectives View

struct MacObjectivesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacObjective.createdAt, order: .reverse) private var objectives: [MacObjective]

    @State private var selectedObjective: MacObjective?
    @State private var showAdd = false
    @State private var statusFilter: String = "all"

    private var filtered: [MacObjective] {
        switch statusFilter {
        case "active":
            return objectives.filter { $0.status == "notStarted" || $0.status == "inProgress" || $0.status == "atRisk" }
        case "completed":
            return objectives.filter { $0.status == "completed" || $0.status == "abandoned" }
        default:
            return objectives
        }
    }

    var body: some View {
        HSplitView {
            // Left: list panel
            VStack(spacing: 0) {
                // Toolbar
                HStack(spacing: 8) {
                    Picker("Filter", selection: $statusFilter) {
                        Text("All").tag("all")
                        Text("Active").tag("active")
                        Text("Completed").tag("completed")
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: .infinity)

                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .buttonStyle(.bordered)
                }
                .padding(12)

                Divider()

                if filtered.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "target")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.nudgeTertiary)
                        Text("No objectives yet")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                        Button("Add Objective") { showAdd = true }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.nudgePrimary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(selection: $selectedObjective) {
                        ForEach(filtered) { objective in
                            ObjectiveRow(objective: objective)
                                .tag(objective)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        if selectedObjective?.id == objective.id { selectedObjective = nil }
                                        deleteObjective(objective)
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
            if let objective = selectedObjective {
                ObjectiveDetailView(objective: objective)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "target")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.nudgeTertiary)
                    Text("Select an objective")
                        .font(NudgeFont.body())
                        .foregroundStyle(Color.nudgeSecondary)
                    Button("New Objective") { showAdd = true }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.nudgePrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.nudgeBackground)
            }
        }
        .navigationTitle("Objectives")
        .sheet(isPresented: $showAdd) {
            AddObjectiveSheet()
        }
    }

    private func deleteObjective(_ obj: MacObjective) {
        MacSupabaseSyncService.shared.deleteObjective(id: obj.id)
        modelContext.delete(obj)
    }
}

// MARK: - Objective Row

struct ObjectiveRow: View {
    let objective: MacObjective

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor(objective.status))
                    .frame(width: 8, height: 8)
                Text(objective.title)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
            }

            HStack(spacing: 6) {
                Text(categoryLabel(objective.category))
                    .font(NudgeFont.caption())
                    .foregroundStyle(Color.nudgePrimary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.nudgePrimary.opacity(0.15))
                    .clipShape(Capsule())

                Spacer()

                Text("\(Int(objective.progress * 100))%")
                    .font(NudgeFont.caption())
                    .foregroundStyle(Color.nudgeTertiary)
            }

            ProgressView(value: objective.progress)
                .tint(statusColor(objective.status))
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ status: String) -> Color {
        switch status {
        case "notStarted": return Color.nudgeTertiary
        case "inProgress": return Color.nudgePrimary
        case "atRisk": return .orange
        case "completed": return .green
        case "abandoned": return .red
        default: return Color.nudgeTertiary
        }
    }

    private func categoryLabel(_ cat: String) -> String {
        switch cat {
        case "career": return "Career"
        case "health": return "Health"
        case "personal": return "Personal"
        case "financial": return "Financial"
        case "relationships": return "Relations"
        case "learning": return "Learning"
        case "creative": return "Creative"
        default: return "Other"
        }
    }
}

// MARK: - Objective Detail View

struct ObjectiveDetailView: View {
    @Bindable var objective: MacObjective
    @Environment(\.modelContext) private var modelContext

    @State private var newKRTitle = ""
    @State private var showAddKR = false

    private let categories: [(String, String)] = [
        ("career", "briefcase"),
        ("health", "heart"),
        ("personal", "person"),
        ("financial", "dollarsign.circle"),
        ("relationships", "person.2"),
        ("learning", "book"),
        ("creative", "paintbrush"),
        ("other", "ellipsis.circle"),
    ]

    private let priorities = ["high", "medium", "low"]
    private let statuses = ["notStarted", "inProgress", "atRisk", "completed", "abandoned"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Progress ring + title
                HStack(alignment: .top, spacing: 20) {
                    ObjectiveProgressRing(progress: objective.progress)
                        .frame(width: 80, height: 80)

                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Objective title", text: $objective.title)
                            .font(NudgeFont.title())
                            .foregroundStyle(.white)
                            .textFieldStyle(.plain)
                            .onChange(of: objective.title) { _, _ in save() }

                        TextField("Description (optional)", text: $objective.objectiveDescription, axis: .vertical)
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                            .textFieldStyle(.plain)
                            .lineLimit(2...4)
                            .onChange(of: objective.objectiveDescription) { _, _ in save() }
                    }
                }

                // Meta pickers
                VStack(spacing: 12) {
                    // Category
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Category")
                            .font(NudgeFont.callout())
                            .foregroundStyle(Color.nudgeSecondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(categories, id: \.0) { cat, icon in
                                    Button {
                                        objective.category = cat
                                        save()
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: icon)
                                                .font(.system(size: 11))
                                            Text(cat.capitalized)
                                                .font(NudgeFont.caption())
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(objective.category == cat ? Color.nudgePrimary : Color.nudgeSurface)
                                        .foregroundStyle(objective.category == cat ? .white : Color.nudgeSecondary)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Priority and Status
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Priority")
                                .font(NudgeFont.callout())
                                .foregroundStyle(Color.nudgeSecondary)
                            Picker("Priority", selection: $objective.priority) {
                                ForEach(priorities, id: \.self) { p in
                                    Text(p.capitalized).tag(p)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: objective.priority) { _, _ in save() }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Status")
                                .font(NudgeFont.callout())
                                .foregroundStyle(Color.nudgeSecondary)
                            Picker("Status", selection: $objective.status) {
                                Text("Not Started").tag("notStarted")
                                Text("In Progress").tag("inProgress")
                                Text("At Risk").tag("atRisk")
                                Text("Completed").tag("completed")
                                Text("Abandoned").tag("abandoned")
                            }
                            .pickerStyle(.menu)
                            .onChange(of: objective.status) { _, _ in save() }
                        }
                    }

                    // Target date
                    HStack {
                        Text("Target Date")
                            .font(NudgeFont.callout())
                            .foregroundStyle(Color.nudgeSecondary)
                        Spacer()
                        if let target = objective.targetDate {
                            Text(target, style: .date)
                                .font(NudgeFont.body())
                                .foregroundStyle(.white)
                        } else {
                            Text("No date")
                                .font(NudgeFont.body())
                                .foregroundStyle(Color.nudgeTertiary)
                        }
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { objective.targetDate ?? Date() },
                                set: { objective.targetDate = $0; save() }
                            ),
                            displayedComponents: [.date]
                        )
                        .labelsHidden()
                        .frame(width: 22)
                        .opacity(0.01)
                        .overlay(
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 14))
                                .foregroundStyle(Color.nudgePrimary)
                                .allowsHitTesting(false)
                        )
                    }
                }
                .padding(16)
                .nudgeCard()

                // Key Results
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Key Results")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)
                        Spacer()
                        Button {
                            showAddKR = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Color.nudgePrimary)
                        }
                        .buttonStyle(.plain)
                    }

                    if let krs = objective.keyResults, !krs.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(krs) { kr in
                                KeyResultRow(keyResult: kr, onDelete: {
                                    deleteKeyResult(kr)
                                })
                            }
                        }
                    } else {
                        Text("No key results yet. Add one to track progress.")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeTertiary)
                            .padding(.vertical, 8)
                    }

                    if showAddKR {
                        HStack(spacing: 8) {
                            TextField("Key result title...", text: $newKRTitle)
                                .textFieldStyle(.roundedBorder)
                                .onSubmit { addKeyResult() }
                            Button("Add") { addKeyResult() }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.nudgePrimary)
                                .disabled(newKRTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            Button("Cancel") {
                                showAddKR = false
                                newKRTitle = ""
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color.nudgeSecondary)
                        }
                    }
                }
                .padding(16)
                .nudgeCard()

                // Save button
                Button {
                    save()
                } label: {
                    Text("Save Changes")
                        .font(NudgeFont.headline())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.nudgePrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
    }

    private func save() {
        objective.updatedAt = Date()
        MacSupabaseSyncService.shared.saveObjective(objective)
    }

    private func addKeyResult() {
        let trimmed = newKRTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let kr = MacKeyResult(title: trimmed)
        modelContext.insert(kr)
        if objective.keyResults == nil {
            objective.keyResults = [kr]
        } else {
            objective.keyResults?.append(kr)
        }
        newKRTitle = ""
        showAddKR = false
        save()
    }

    private func deleteKeyResult(_ kr: MacKeyResult) {
        objective.keyResults?.removeAll { $0.id == kr.id }
        modelContext.delete(kr)
        save()
    }
}

// MARK: - Key Result Row

struct KeyResultRow: View {
    @Bindable var keyResult: MacKeyResult
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    keyResult.isCompleted.toggle()
                    if keyResult.isCompleted {
                        keyResult.currentValue = keyResult.targetValue
                    }
                } label: {
                    Image(systemName: keyResult.isCompleted ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(keyResult.isCompleted ? .green : Color.nudgeTertiary)
                }
                .buttonStyle(.plain)

                Text(keyResult.title)
                    .font(NudgeFont.body())
                    .foregroundStyle(keyResult.isCompleted ? Color.nudgeTertiary : .white)
                    .strikethrough(keyResult.isCompleted)

                Spacer()

                Text("\(Int(keyResult.currentValue))/\(Int(keyResult.targetValue)) \(keyResult.unit)")
                    .font(NudgeFont.caption())
                    .foregroundStyle(Color.nudgeTertiary)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.nudgeTertiary)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                Slider(
                    value: $keyResult.currentValue,
                    in: 0...keyResult.targetValue
                )
                .tint(Color.nudgePrimary)
            }

            ProgressView(value: keyResult.progress)
                .tint(keyResult.isCompleted ? .green : Color.nudgePrimary)
        }
        .padding(10)
        .background(Color.nudgeBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.nudgeBorder, lineWidth: 1)
        )
    }
}

// MARK: - Progress Ring

struct ObjectiveProgressRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.nudgeSurface, lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    progress >= 1 ? Color.green : Color.nudgePrimary,
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.4), value: progress)
            Text("\(Int(progress * 100))%")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Add Objective Sheet

struct AddObjectiveSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var category = "personal"
    @State private var hasTargetDate = false
    @State private var targetDate = Date().addingTimeInterval(30 * 24 * 3600)

    private let categories = ["career", "health", "personal", "financial", "relationships", "learning", "creative", "other"]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("New Objective")
                .font(NudgeFont.title())
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 6) {
                Text("Title")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                TextField("What do you want to achieve?", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { if !title.isEmpty { save() } }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Category")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                Picker("Category", selection: $category) {
                    ForEach(categories, id: \.self) { cat in
                        Text(cat.capitalized).tag(cat)
                    }
                }
                .pickerStyle(.menu)
            }

            HStack {
                Toggle("Target Date", isOn: $hasTargetDate)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                if hasTargetDate {
                    Spacer()
                    DatePicker("", selection: $targetDate, displayedComponents: [.date])
                        .labelsHidden()
                }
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
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440, height: 320)
        .background(Color.nudgeBackground)
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let obj = MacObjective(title: trimmed)
        obj.category = category
        if hasTargetDate { obj.targetDate = targetDate }
        modelContext.insert(obj)
        MacSupabaseSyncService.shared.saveObjective(obj)
        dismiss()
    }
}
