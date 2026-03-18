import SwiftUI
import SwiftData
import Charts

struct MacJournalView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacJournalEntry.createdAt, order: .reverse) private var entries: [MacJournalEntry]

    @State private var selectedEntry: MacJournalEntry?
    @State private var showAdd = false
    @State private var activeTab: JournalTab = .entries

    enum JournalTab: String, CaseIterable {
        case entries = "Entries"
        case mood = "Mood"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Tab picker
            Picker("View", selection: $activeTab) {
                ForEach(JournalTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Divider()

            switch activeTab {
            case .entries:
                entriesView
            case .mood:
                JournalMoodView(entries: entries)
            }
        }
        .background(Color.nudgeBackground)
        .navigationTitle("Journal")
        .sheet(isPresented: $showAdd) {
            MacAddJournalEntryView()
        }
    }

    private var entriesView: some View {
        HSplitView {
            // Entry list
            VStack(spacing: 0) {
                HStack {
                    Text("Journal")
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

                if entries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "book.pages")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.nudgeTertiary)
                        Text("No entries yet")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(entries, selection: $selectedEntry) { entry in
                        JournalEntryRow(entry: entry)
                            .tag(entry)
                            .contextMenu {
                                Button(role: .destructive) {
                                    if selectedEntry?.id == entry.id { selectedEntry = nil }
                                    MacSupabaseSyncService.shared.deleteJournalEntry(id: entry.id)
                                    modelContext.delete(entry)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                    .listStyle(.inset)
                }
            }
            .frame(minWidth: 220, maxWidth: 280)
            .background(Color.nudgeBackground)

            // Entry detail / editor
            if let entry = selectedEntry {
                JournalDetailView(entry: entry)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "book.pages")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.nudgeTertiary)
                    Text("Select an entry to read")
                        .font(NudgeFont.body())
                        .foregroundStyle(Color.nudgeSecondary)
                    Button("New Entry") { showAdd = true }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.nudgePrimary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.nudgeBackground)
            }
        }
    }
}

// MARK: - Mood View

struct JournalMoodView: View {
    let entries: [MacJournalEntry]

    private var last30Entries: [MacJournalEntry] {
        Array(entries.prefix(30).reversed())
    }

    private var averageMood: Double {
        guard !entries.isEmpty else { return 0 }
        let sum = entries.prefix(30).reduce(0) { $0 + $1.mood }
        return Double(sum) / Double(min(entries.count, 30))
    }

    private var bestMoodEntry: MacJournalEntry? {
        entries.max(by: { $0.mood < $1.mood })
    }

    private var worstMoodEntry: MacJournalEntry? {
        entries.min(by: { $0.mood < $1.mood })
    }

    private var moodDistribution: [(Int, Int)] {
        (1...5).map { level in
            (level, entries.filter { $0.mood == level }.count)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if entries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 48))
                            .foregroundStyle(Color.nudgeTertiary)
                        Text("No entries to analyze yet")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 60)
                } else {
                    // Summary cards
                    HStack(spacing: 12) {
                        MoodSummaryCard(
                            title: "Average Mood",
                            value: String(format: "%.1f/5", averageMood),
                            subtitle: moodLabelFor(averageMood),
                            color: moodColor(for: Int(averageMood.rounded()))
                        )
                        if let best = bestMoodEntry {
                            MoodSummaryCard(
                                title: "Best Day",
                                value: best.moodEmoji,
                                subtitle: best.createdAt.formatted(date: .abbreviated, time: .omitted),
                                color: .green
                            )
                        }
                        if let worst = worstMoodEntry {
                            MoodSummaryCard(
                                title: "Hardest Day",
                                value: worst.moodEmoji,
                                subtitle: worst.createdAt.formatted(date: .abbreviated, time: .omitted),
                                color: .orange
                            )
                        }
                    }

                    // Mood line chart
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Mood Over Time (Last 30 Entries)")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)

                        Chart {
                            ForEach(Array(last30Entries.enumerated()), id: \.offset) { index, entry in
                                LineMark(
                                    x: .value("Entry", index + 1),
                                    y: .value("Mood", entry.mood)
                                )
                                .foregroundStyle(Color.nudgePrimary.gradient)
                                .interpolationMethod(.catmullRom)

                                PointMark(
                                    x: .value("Entry", index + 1),
                                    y: .value("Mood", entry.mood)
                                )
                                .foregroundStyle(moodColor(for: entry.mood))
                                .symbolSize(35)
                            }

                            RuleMark(y: .value("Average", averageMood))
                                .foregroundStyle(Color.nudgeAccent.opacity(0.5))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .annotation(position: .trailing) {
                                    Text("avg")
                                        .font(NudgeFont.caption())
                                        .foregroundStyle(Color.nudgeAccent)
                                }
                        }
                        .chartYScale(domain: 1...5)
                        .chartYAxis {
                            AxisMarks(values: [1, 2, 3, 4, 5]) { value in
                                AxisGridLine().foregroundStyle(Color.nudgeBorder)
                                AxisValueLabel {
                                    if let v = value.as(Int.self) {
                                        let labels = ["", "Awful", "Bad", "Okay", "Good", "Great"]
                                        Text(labels[safe: v] ?? "")
                                            .font(.system(size: 10))
                                            .foregroundStyle(Color.nudgeSecondary)
                                    }
                                }
                            }
                        }
                        .chartXAxis {
                            AxisMarks { _ in
                                AxisValueLabel()
                                    .foregroundStyle(Color.nudgeSecondary)
                            }
                        }
                        .frame(height: 200)
                    }
                    .padding(16)
                    .nudgeCard()

                    // Mood distribution bar chart
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Mood Distribution")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)

                        Chart {
                            ForEach(moodDistribution, id: \.0) { level, count in
                                BarMark(
                                    x: .value("Mood", moodEmoji(for: level)),
                                    y: .value("Count", count)
                                )
                                .foregroundStyle(moodColor(for: level).gradient)
                                .cornerRadius(4)
                            }
                        }
                        .chartXAxis {
                            AxisMarks { _ in
                                AxisValueLabel()
                                    .foregroundStyle(Color.nudgeSecondary)
                            }
                        }
                        .chartYAxis {
                            AxisMarks { _ in
                                AxisGridLine().foregroundStyle(Color.nudgeBorder)
                                AxisValueLabel().foregroundStyle(Color.nudgeSecondary)
                            }
                        }
                        .frame(height: 160)
                    }
                    .padding(16)
                    .nudgeCard()
                }
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
    }

    private func moodColor(for mood: Int) -> Color {
        switch mood {
        case 1: return .red
        case 2: return .orange
        case 3: return .yellow
        case 4: return Color.nudgePrimary
        case 5: return .green
        default: return Color.nudgeTertiary
        }
    }

    private func moodEmoji(for mood: Int) -> String {
        switch mood {
        case 1: return "\u{1F61E}"
        case 2: return "\u{1F615}"
        case 3: return "\u{1F610}"
        case 4: return "\u{1F60A}"
        case 5: return "\u{1F604}"
        default: return ""
        }
    }

    private func moodLabelFor(_ value: Double) -> String {
        switch Int(value.rounded()) {
        case 1: return "Awful"
        case 2: return "Bad"
        case 3: return "Okay"
        case 4: return "Good"
        case 5: return "Great"
        default: return "—"
        }
    }
}

// MARK: - Mood Summary Card

struct MoodSummaryCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(NudgeFont.caption())
                .foregroundStyle(Color.nudgeTertiary)
            Text(value)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(color)
            Text(subtitle)
                .font(NudgeFont.caption())
                .foregroundStyle(Color.nudgeSecondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nudgeCard()
    }
}

// MARK: - Array Safe Subscript

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Journal Entry Row

struct JournalEntryRow: View {
    let entry: MacJournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.moodEmoji)
                Text(entry.createdAt, style: .date)
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                Spacer()
            }
            Text(entry.content)
                .font(NudgeFont.body())
                .foregroundStyle(.white)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Journal Detail View

struct JournalDetailView: View {
    @Bindable var entry: MacJournalEntry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(entry.moodEmoji)
                        .font(.system(size: 32))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.moodLabel)
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)
                        Text(entry.createdAt, style: .date)
                            .font(NudgeFont.callout())
                            .foregroundStyle(Color.nudgeTertiary)
                    }
                    Spacer()
                    Text(entry.createdAt, style: .time)
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeTertiary)
                }

                Divider()

                Text(entry.content)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
    }
}

// MARK: - Add Journal Entry View

struct MacAddJournalEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var content = ""
    @State private var mood = 3

    private let moods = [(1, "\u{1F61E}"), (2, "\u{1F615}"), (3, "\u{1F610}"), (4, "\u{1F60A}"), (5, "\u{1F604}")]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("New Journal Entry")
                .font(NudgeFont.title())
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 8) {
                Text("How are you feeling?")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)

                HStack(spacing: 16) {
                    ForEach(moods, id: \.0) { value, emoji in
                        Button {
                            mood = value
                        } label: {
                            Text(emoji)
                                .font(.system(size: 28))
                                .padding(6)
                                .background(mood == value ? Color.nudgePrimary.opacity(0.2) : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("What's on your mind?")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)
                TextEditor(text: $content)
                    .font(NudgeFont.body())
                    .frame(height: 160)
                    .scrollContentBackground(.hidden)
                    .background(Color.nudgeSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.nudgeBorder, lineWidth: 1)
                    )
            }

            Spacer()

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.escape, modifiers: [])
                Spacer()
                Button("Save") { save() }
                    .keyboardShortcut(.return, modifiers: [.command])
                    .buttonStyle(.borderedProminent)
                    .tint(Color.nudgePrimary)
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 480, height: 400)
        .background(Color.nudgeBackground)
    }

    private func save() {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let entry = MacJournalEntry(content: trimmed, mood: mood)
        modelContext.insert(entry)
        MacSupabaseSyncService.shared.saveJournalEntry(entry)
        dismiss()
    }
}
