import SwiftUI
import SwiftData

// MARK: - Tags View

struct MacTagsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacTag.createdAt, order: .forward) private var tags: [MacTag]

    @State private var newTagName = ""
    @State private var selectedColor = "#0086E3"

    private let presetColors: [(String, Color)] = [
        ("#0086E3", Color.nudgePrimary),
        ("#E8704E", Color.nudgeAccent),
        ("#34C759", .green),
        ("#FF9500", .orange),
        ("#AF52DE", .purple),
        ("#FF3B30", .red),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Tags")
                    .font(NudgeFont.title())
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 16)

            Divider()

            // Tag list
            if tags.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tag")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.nudgeTertiary)
                    Text("No tags yet")
                        .font(NudgeFont.body())
                        .foregroundStyle(Color.nudgeSecondary)
                    Text("Create tags to organize your reminders and events")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeTertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                List {
                    ForEach(tags) { tag in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(Color(hex: tag.colorHex))
                                .frame(width: 12, height: 12)
                            Text(tag.name)
                                .font(NudgeFont.body())
                                .foregroundStyle(.white)
                            Spacer()
                        }
                        .padding(.vertical, 2)
                        .contextMenu {
                            Button(role: .destructive) {
                                deleteTag(tag)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            deleteTag(tags[index])
                        }
                    }
                }
                .listStyle(.inset)
            }

            Divider()

            // Add tag row
            VStack(alignment: .leading, spacing: 10) {
                Text("New Tag")
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeSecondary)

                HStack(spacing: 10) {
                    TextField("Tag name...", text: $newTagName)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { addTag() }

                    // Color picker
                    HStack(spacing: 6) {
                        ForEach(presetColors, id: \.0) { hex, color in
                            Button {
                                selectedColor = hex
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(color)
                                        .frame(width: 18, height: 18)
                                    if selectedColor == hex {
                                        Circle()
                                            .stroke(.white, lineWidth: 2)
                                            .frame(width: 22, height: 22)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button("Add") { addTag() }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.nudgePrimary)
                        .disabled(newTagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
        }
        .background(Color.nudgeBackground)
        .frame(minWidth: 380, minHeight: 320)
    }

    private func addTag() {
        let trimmed = newTagName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !tags.contains(where: { $0.name.lowercased() == trimmed.lowercased() }) else { return }
        let tag = MacTag(name: trimmed, colorHex: selectedColor)
        modelContext.insert(tag)
        newTagName = ""
    }

    private func deleteTag(_ tag: MacTag) {
        modelContext.delete(tag)
    }
}

// MARK: - Color Hex Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 134, 227)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
