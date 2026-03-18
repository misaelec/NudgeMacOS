import SwiftUI
import SwiftData

struct MacJournalView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacJournalEntry.createdAt, order: .reverse) private var entries: [MacJournalEntry]

    @State private var selectedEntry: MacJournalEntry?
    @State private var showAdd = false

    var body: some View {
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
        .navigationTitle("Journal")
        .sheet(isPresented: $showAdd) {
            MacAddJournalEntryView()
        }
    }
}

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

struct MacAddJournalEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var content = ""
    @State private var mood = 3

    private let moods = [(1, "😞"), (2, "😕"), (3, "😐"), (4, "😊"), (5, "😄")]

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
