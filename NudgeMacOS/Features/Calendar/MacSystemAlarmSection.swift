import SwiftUI

struct MacSystemAlarmSection: View {
    @Binding var hasSystemAlarm: Bool
    @Binding var systemAlarmOffset: Int   // 0 = at event time

    private let offsetOptions: [(label: String, minutes: Int)] = [
        ("At event time", 0),
        ("5 min before",  5),
        ("10 min before", 10),
        ("20 min before", 20),
        ("30 min before", 30),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()

            // Toggle row
            HStack(spacing: 10) {
                Image(systemName: "alarm.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.nudgePrimary)
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Notification Alarm")
                        .font(NudgeFont.body())
                        .foregroundStyle(.white)
                    Text("Alerts you with a system notification")
                        .font(NudgeFont.caption())
                        .foregroundStyle(Color.nudgeTertiary)
                }

                Spacer()

                Toggle("", isOn: $hasSystemAlarm)
                    .labelsHidden()
                    .tint(Color.nudgePrimary)
                    .onChange(of: hasSystemAlarm) { _, enabled in
                        if !enabled { systemAlarmOffset = 0 }
                    }
            }

            // Offset picker — shown only when enabled
            if hasSystemAlarm {
                VStack(alignment: .leading, spacing: 6) {
                    Text("When to notify")
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeSecondary)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))], spacing: 8) {
                        ForEach(offsetOptions, id: \.minutes) { option in
                            MacAlarmOffsetButton(
                                label: option.label,
                                isSelected: systemAlarmOffset == option.minutes
                            ) {
                                systemAlarmOffset = option.minutes
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: hasSystemAlarm)
    }
}

private struct MacAlarmOffsetButton: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .semibold))
                }
                Text(label)
                    .font(NudgeFont.callout())
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isSelected ? Color.nudgePrimary.opacity(0.15) : Color.nudgeSurface)
                    .stroke(isSelected ? Color.nudgePrimary.opacity(0.5) : Color.nudgeBorder, lineWidth: 1)
            )
            .foregroundStyle(isSelected ? Color.nudgePrimary : .white)
        }
        .buttonStyle(.plain)
    }
}
