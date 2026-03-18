import SwiftUI
import SwiftData

struct MacFocusView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacFocusSession.completedAt, order: .reverse) private var sessions: [MacFocusSession]
    @Query(filter: #Predicate<MacReminder> { !$0.isCompleted }) private var pendingReminders: [MacReminder]

    @State private var mode: FocusMode = .pomodoro
    @State private var timerState: TimerState = .idle
    @State private var secondsRemaining: Int = 25 * 60
    @State private var timer: Timer?
    @State private var dockBadgeTimer: Timer?
    @State private var currentRound = 1
    @State private var totalRounds = 4

    enum FocusMode: String, CaseIterable {
        case pomodoro = "Focus 25"
        case short = "Short Break"
        case long = "Long Break"

        var seconds: Int {
            switch self {
            case .pomodoro: return 25 * 60
            case .short: return 5 * 60
            case .long: return 15 * 60
            }
        }
    }

    enum TimerState { case idle, running, paused }

    private var progress: Double {
        let total = Double(mode.seconds)
        return (total - Double(secondsRemaining)) / total
    }

    private var timeString: String {
        let m = secondsRemaining / 60
        let s = secondsRemaining % 60
        return String(format: "%02d:%02d", m, s)
    }

    private var thisWeekMinutes: Int {
        let weekAgo = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: Date())!
        return sessions.filter { $0.completedAt >= weekAgo }.reduce(0) { $0 + $1.durationMinutes }
    }

    var body: some View {
        HStack(spacing: 0) {
            // Timer panel
            VStack(spacing: 32) {
                Spacer()

                // Mode picker
                Picker("Mode", selection: $mode) {
                    ForEach(FocusMode.allCases, id: \.self) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 360)
                .onChange(of: mode) { _, newMode in
                    stopTimer()
                    secondsRemaining = newMode.seconds
                }

                // Timer ring
                ZStack {
                    Circle()
                        .stroke(Color.nudgeSurface, lineWidth: 12)
                        .frame(width: 240, height: 240)

                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(
                            mode == .pomodoro ? Color.nudgePrimary : Color.nudgeAccent,
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .frame(width: 240, height: 240)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.3), value: progress)

                    VStack(spacing: 4) {
                        Text(timeString)
                            .font(.system(size: 52, weight: .thin, design: .monospaced))
                            .foregroundStyle(.white)

                        if mode == .pomodoro {
                            Text("Round \(currentRound)/\(totalRounds)")
                                .font(NudgeFont.callout())
                                .foregroundStyle(Color.nudgeTertiary)
                        } else {
                            Text(mode.rawValue)
                                .font(NudgeFont.callout())
                                .foregroundStyle(Color.nudgeTertiary)
                        }
                    }
                }

                // Controls
                HStack(spacing: 20) {
                    Button {
                        stopTimer()
                    } label: {
                        Image(systemName: "stop.circle")
                            .font(.system(size: 36))
                            .foregroundStyle(timerState == .idle ? Color.nudgeTertiary : Color.nudgeSecondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(timerState == .idle)

                    Button {
                        switch timerState {
                        case .idle: startTimer()
                        case .running: pauseTimer()
                        case .paused: resumeTimer()
                        }
                    } label: {
                        Image(systemName: timerState == .running ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(mode == .pomodoro ? Color.nudgePrimary : Color.nudgeAccent)
                    }
                    .buttonStyle(.plain)

                    Button {
                        skipToNext()
                    } label: {
                        Image(systemName: "forward.end.circle")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.nudgeSecondary)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(Color.nudgeBackground)

            Divider()

            // Stats panel
            VStack(alignment: .leading, spacing: 20) {
                Text("Stats")
                    .font(NudgeFont.headline())
                    .foregroundStyle(.white)

                HStack(spacing: 12) {
                    MiniStatCard(
                        title: "This week",
                        value: "\(sessions.filter { Calendar.current.date(byAdding: .weekOfYear, value: -1, to: Date())! <= $0.completedAt }.count)",
                        subtitle: "sessions"
                    )
                    MiniStatCard(
                        title: "Focus time",
                        value: String(format: "%.1fh", Double(thisWeekMinutes) / 60),
                        subtitle: "this week"
                    )
                }

                Text("Recent Sessions")
                    .font(NudgeFont.headline())
                    .foregroundStyle(.white)

                if sessions.isEmpty {
                    Text("No sessions yet")
                        .font(NudgeFont.body())
                        .foregroundStyle(Color.nudgeTertiary)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(Array(sessions.prefix(20))) { session in
                                HStack {
                                    Image(systemName: "timer")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.nudgePrimary)
                                    Text("\(session.durationMinutes) min")
                                        .font(NudgeFont.body())
                                        .foregroundStyle(.white)
                                    Spacer()
                                    Text(session.completedAt, style: .relative)
                                        .font(NudgeFont.callout())
                                        .foregroundStyle(Color.nudgeTertiary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .nudgeCard()
                            }
                        }
                    }
                }

                Spacer()
            }
            .padding(20)
            .frame(width: 240)
            .background(Color.nudgeBackground)
        }
        .navigationTitle("Focus")
        .onDisappear {
            // Restore dock badge to pending reminders when leaving focus
            if timerState != .idle {
                restoreDockBadge()
            }
        }
    }

    private func startTimer() {
        timerState = .running
        scheduleTimer()
        startDockBadgeUpdates()
    }

    private func pauseTimer() {
        timerState = .paused
        timer?.invalidate()
        timer = nil
        stopDockBadgeUpdates()
        restoreDockBadge()
    }

    private func resumeTimer() {
        timerState = .running
        scheduleTimer()
        startDockBadgeUpdates()
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        timerState = .idle
        secondsRemaining = mode.seconds
        stopDockBadgeUpdates()
        restoreDockBadge()
    }

    private func scheduleTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if secondsRemaining > 0 {
                secondsRemaining -= 1
            } else {
                timerFinished()
            }
        }
    }

    private func timerFinished() {
        timer?.invalidate()
        timer = nil
        timerState = .idle
        stopDockBadgeUpdates()

        if mode == .pomodoro {
            let session = MacFocusSession(durationMinutes: 25)
            modelContext.insert(session)
            MacSupabaseSyncService.shared.saveFocusSession(durationMinutes: 25)

            if currentRound < totalRounds {
                currentRound += 1
                mode = .short
            } else {
                currentRound = 1
                mode = .long
            }
        } else {
            mode = .pomodoro
        }

        secondsRemaining = mode.seconds
        restoreDockBadge()
        NSSound.beep()
    }

    private func skipToNext() {
        stopTimer()
        if mode == .pomodoro {
            if currentRound < totalRounds {
                currentRound += 1
                mode = .short
            } else {
                currentRound = 1
                mode = .long
            }
        } else {
            mode = .pomodoro
        }
        secondsRemaining = mode.seconds
    }

    // MARK: - Dock Badge

    private func startDockBadgeUpdates() {
        updateFocusDockBadge()
        dockBadgeTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            updateFocusDockBadge()
        }
    }

    private func stopDockBadgeUpdates() {
        dockBadgeTimer?.invalidate()
        dockBadgeTimer = nil
    }

    private func updateFocusDockBadge() {
        let m = secondsRemaining / 60
        let s = secondsRemaining % 60
        NSApp.dockTile.badgeLabel = String(format: "%02d:%02d", m, s)
    }

    private func restoreDockBadge() {
        AppDelegate.shared?.updateDockBadge(count: pendingReminders.count)
    }
}

struct MiniStatCard: View {
    let title: String
    let value: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(NudgeFont.caption())
                .foregroundStyle(Color.nudgeTertiary)
            Text(value)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
            Text(subtitle)
                .font(NudgeFont.caption())
                .foregroundStyle(Color.nudgeTertiary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nudgeCard()
    }
}
