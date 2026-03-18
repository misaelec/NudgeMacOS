import SwiftUI
import SwiftData
import Charts

// MARK: - Statistics View

struct MacStatisticsView: View {
    @Query(sort: \MacFocusSession.completedAt, order: .reverse) private var focusSessions: [MacFocusSession]
    @Query(sort: \MacReminder.createdAt, order: .reverse) private var reminders: [MacReminder]
    @Query(sort: \MacJournalEntry.createdAt, order: .reverse) private var journalEntries: [MacJournalEntry]

    // MARK: Computed stats

    private var last7DaysFocus: [(String, Int)] {
        let cal = Calendar.current
        return (0..<7).reversed().map { offset -> (String, Int) in
            let day = cal.date(byAdding: .day, value: -offset, to: Date())!
            let dayStart = cal.startOfDay(for: day)
            let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart)!
            let minutes = focusSessions
                .filter { $0.completedAt >= dayStart && $0.completedAt < dayEnd }
                .reduce(0) { $0 + $1.durationMinutes }
            let label = cal.shortWeekdaySymbols[cal.component(.weekday, from: day) - 1]
            return (label, minutes)
        }
    }

    private var completedCount: Int { reminders.filter { $0.isCompleted }.count }
    private var pendingCount: Int { reminders.filter { !$0.isCompleted }.count }

    private var last14MoodEntries: [(Int, Int)] {
        Array(journalEntries.prefix(14).reversed().enumerated().map { ($0.offset + 1, $0.element.mood) })
    }

    private var totalFocusSessions: Int { focusSessions.count }

    private var bestStreak: Int {
        let cal = Calendar.current
        guard !focusSessions.isEmpty else { return 0 }
        let days = Set(focusSessions.map { cal.startOfDay(for: $0.completedAt) }).sorted()
        var maxStreak = 1
        var currentStreak = 1
        for i in 1..<days.count {
            let diff = cal.dateComponents([.day], from: days[i-1], to: days[i]).day ?? 0
            if diff == 1 {
                currentStreak += 1
                maxStreak = max(maxStreak, currentStreak)
            } else if diff > 1 {
                currentStreak = 1
            }
        }
        return maxStreak
    }

    private var remindersCompletedThisWeek: Int {
        let weekAgo = Calendar.current.date(byAdding: .weekOfYear, value: -1, to: Date())!
        return reminders.filter { $0.isCompleted && ($0.completedAt ?? Date.distantPast) >= weekAgo }.count
    }

    private var journalEntriesThisMonth: Int {
        let monthAgo = Calendar.current.date(byAdding: .month, value: -1, to: Date())!
        return journalEntries.filter { $0.createdAt >= monthAgo }.count
    }

    private var completionPercent: Int {
        let total = completedCount + pendingCount
        guard total > 0 else { return 0 }
        return Int(Double(completedCount) / Double(total) * 100)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Statistics")
                    .font(NudgeFont.largeTitle())
                    .foregroundStyle(.white)

                // Stat cards row
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCard(title: "Focus Sessions", value: "\(totalFocusSessions)", icon: "timer", color: Color.nudgePrimary)
                    StatCard(title: "Best Streak", value: "\(bestStreak) days", icon: "flame", color: Color.nudgeAccent)
                    StatCard(title: "Done This Week", value: "\(remindersCompletedThisWeek)", icon: "checkmark.circle", color: .green)
                    StatCard(title: "Journal / Month", value: "\(journalEntriesThisMonth)", icon: "book.pages", color: Color(red: 0.6, green: 0.4, blue: 0.9))
                }

                HStack(alignment: .top, spacing: 16) {
                    // Focus bar chart
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Focus Time — Last 7 Days")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)

                        if focusSessions.isEmpty {
                            emptyChart(message: "No focus sessions yet")
                        } else {
                            Chart {
                                ForEach(last7DaysFocus, id: \.0) { day, minutes in
                                    BarMark(
                                        x: .value("Day", day),
                                        y: .value("Minutes", minutes)
                                    )
                                    .foregroundStyle(Color.nudgePrimary.gradient)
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
                                    AxisGridLine()
                                        .foregroundStyle(Color.nudgeBorder)
                                    AxisValueLabel()
                                        .foregroundStyle(Color.nudgeSecondary)
                                }
                            }
                            .frame(height: 180)
                        }
                    }
                    .padding(16)
                    .nudgeCard()
                    .frame(maxWidth: .infinity)

                    // Reminders donut chart
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Reminders Completion")
                            .font(NudgeFont.headline())
                            .foregroundStyle(.white)

                        if reminders.isEmpty {
                            emptyChart(message: "No reminders yet")
                        } else {
                            ZStack {
                                Chart {
                                    SectorMark(
                                        angle: .value("Completed", completedCount),
                                        innerRadius: .ratio(0.6),
                                        angularInset: 2
                                    )
                                    .foregroundStyle(.green.gradient)
                                    .cornerRadius(4)

                                    SectorMark(
                                        angle: .value("Pending", max(pendingCount, 1)),
                                        innerRadius: .ratio(0.6),
                                        angularInset: 2
                                    )
                                    .foregroundStyle(Color.nudgeSurface.gradient)
                                    .cornerRadius(4)
                                }
                                .frame(height: 180)

                                VStack(spacing: 2) {
                                    Text("\(completionPercent)%")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundStyle(.white)
                                    Text("complete")
                                        .font(NudgeFont.caption())
                                        .foregroundStyle(Color.nudgeTertiary)
                                }
                            }

                            HStack(spacing: 12) {
                                LegendDot(color: .green, label: "Done (\(completedCount))")
                                LegendDot(color: Color.nudgeSurface, label: "Pending (\(pendingCount))")
                            }
                        }
                    }
                    .padding(16)
                    .nudgeCard()
                    .frame(maxWidth: .infinity)
                }

                // Journal mood line chart
                VStack(alignment: .leading, spacing: 12) {
                    Text("Mood Trend — Last 14 Entries")
                        .font(NudgeFont.headline())
                        .foregroundStyle(.white)

                    if journalEntries.isEmpty {
                        emptyChart(message: "No journal entries yet")
                    } else {
                        Chart {
                            ForEach(last14MoodEntries, id: \.0) { index, mood in
                                LineMark(
                                    x: .value("Entry", index),
                                    y: .value("Mood", mood)
                                )
                                .foregroundStyle(Color.nudgePrimary.gradient)
                                .interpolationMethod(.catmullRom)

                                PointMark(
                                    x: .value("Entry", index),
                                    y: .value("Mood", mood)
                                )
                                .foregroundStyle(Color.nudgePrimary)
                                .symbolSize(40)
                            }
                        }
                        .chartYScale(domain: 1...5)
                        .chartYAxis {
                            AxisMarks(values: [1, 2, 3, 4, 5]) { value in
                                AxisGridLine()
                                    .foregroundStyle(Color.nudgeBorder)
                                AxisValueLabel {
                                    if let v = value.as(Int.self) {
                                        let labels = ["", "Awful", "Bad", "Okay", "Good", "Great"]
                                        Text(labels[v])
                                            .font(NudgeFont.caption())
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
                }
                .padding(16)
                .nudgeCard()
            }
            .padding(24)
        }
        .background(Color.nudgeBackground)
        .navigationTitle("Statistics")
    }

    @ViewBuilder
    private func emptyChart(message: String) -> some View {
        HStack {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "chart.bar")
                    .font(.system(size: 28))
                    .foregroundStyle(Color.nudgeTertiary)
                Text(message)
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeTertiary)
            }
            Spacer()
        }
        .frame(height: 160)
    }
}

// MARK: - Legend Dot

struct LegendDot: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(NudgeFont.caption())
                .foregroundStyle(Color.nudgeSecondary)
        }
    }
}
