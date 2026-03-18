import SwiftUI
import SwiftData

struct MacCalendarView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacEvent.date) private var events: [MacEvent]

    @State private var selectedDate = Date()
    @State private var showAdd = false
    @State private var selectedEvent: MacEvent?

    private var calendar: Calendar { Calendar.current }

    private var eventsForSelectedDate: [MacEvent] {
        let start = calendar.startOfDay(for: selectedDate)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        return events.filter { $0.date >= start && $0.date < end }
    }

    private var datesWithEvents: Set<Date> {
        Set(events.map { calendar.startOfDay(for: $0.date) })
    }

    var body: some View {
        HSplitView {
            // Calendar picker + day events
            VStack(spacing: 0) {
                calendarGrid
                    .padding(16)

                Divider()

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(selectedDate, style: .date)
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

                    if eventsForSelectedDate.isEmpty {
                        Text("No events")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeTertiary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(eventsForSelectedDate) { event in
                            EventRow(event: event)
                                .onTapGesture { selectedEvent = event }
                                .contextMenu {
                                    if !event.isGoogleEvent {
                                        Button(role: .destructive) {
                                            deleteEvent(event)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                                }
                        }
                    }
                }

                Spacer()
            }
            .frame(minWidth: 280, maxWidth: 320)
            .background(Color.nudgeBackground)

            // Month overview / upcoming
            VStack(alignment: .leading, spacing: 0) {
                Text("Upcoming Events")
                    .font(NudgeFont.headline())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)

                Divider()

                if events.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "calendar")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.nudgeTertiary)
                        Text("No upcoming events")
                            .font(NudgeFont.body())
                            .foregroundStyle(Color.nudgeSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(upcomingEvents) { event in
                            UpcomingEventRow(event: event)
                                .onTapGesture {
                                    selectedDate = event.date
                                }
                        }
                    }
                    .listStyle(.inset)
                }
            }
            .background(Color.nudgeBackground)
        }
        .navigationTitle("Calendar")
        .sheet(isPresented: $showAdd) {
            MacAddEventView(initialDate: selectedDate)
        }
        .sheet(item: $selectedEvent) { event in
            MacEditEventView(event: event)
        }
    }

    private var upcomingEvents: [MacEvent] {
        let now = Date()
        return events.filter { $0.date >= now }.prefix(50).map { $0 }
    }

    private func deleteEvent(_ event: MacEvent) {
        MacAlarmService.shared.cancelAlarmForEvent(event)
        MacSupabaseSyncService.shared.deleteCalendarEvent(id: event.id)
        modelContext.delete(event)
    }

    // MARK: - Calendar Grid

    private var calendarGrid: some View {
        VStack(spacing: 8) {
            // Month navigation
            HStack {
                Button {
                    selectedDate = calendar.date(byAdding: .month, value: -1, to: selectedDate) ?? selectedDate
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.nudgeSecondary)

                Spacer()

                Text(selectedDate, format: .dateTime.month(.wide).year())
                    .font(NudgeFont.headline())
                    .foregroundStyle(.white)

                Spacer()

                Button {
                    selectedDate = calendar.date(byAdding: .month, value: 1, to: selectedDate) ?? selectedDate
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.nudgeSecondary)
            }

            // Day of week headers
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 4) {
                ForEach(["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"], id: \.self) { day in
                    Text(day)
                        .font(NudgeFont.caption())
                        .foregroundStyle(Color.nudgeTertiary)
                        .frame(maxWidth: .infinity)
                }

                ForEach(calendarDays, id: \.self) { date in
                    DayCell(
                        date: date,
                        isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                        isToday: calendar.isDateInToday(date),
                        hasEvents: datesWithEvents.contains(calendar.startOfDay(for: date)),
                        isCurrentMonth: date != Date.distantPast
                    ) {
                        if date != Date.distantPast {
                            selectedDate = date
                        }
                    }
                }
            }
        }
    }

    private var calendarDays: [Date] {
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate)),
              let monthEnd = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: monthStart) else { return [] }

        let firstWeekday = calendar.component(.weekday, from: monthStart) - 1
        let daysInMonth = calendar.component(.day, from: monthEnd)

        var days: [Date] = Array(repeating: Date.distantPast, count: firstWeekday)
        for day in 1...daysInMonth {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                days.append(date)
            }
        }
        // Pad to complete last row
        while days.count % 7 != 0 { days.append(Date.distantPast) }
        return days
    }
}

struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasEvents: Bool
    let isCurrentMonth: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isSelected {
                    Circle()
                        .fill(Color.nudgePrimary)
                        .frame(width: 28, height: 28)
                } else if isToday {
                    Circle()
                        .stroke(Color.nudgePrimary, lineWidth: 1.5)
                        .frame(width: 28, height: 28)
                }

                VStack(spacing: 2) {
                    if isCurrentMonth {
                        Text(date, format: .dateTime.day())
                            .font(.system(size: 12, weight: isToday ? .semibold : .regular))
                            .foregroundStyle(isSelected ? .white : isCurrentMonth ? .white : Color.nudgeTertiary)

                        if hasEvents {
                            Circle()
                                .fill(isSelected ? .white : Color.nudgePrimary)
                                .frame(width: 4, height: 4)
                        }
                    }
                }
            }
            .frame(height: 36)
        }
        .buttonStyle(.plain)
    }
}

struct EventRow: View {
    let event: MacEvent

    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(event.isGoogleEvent ? Color.nudgeAccent : Color.nudgePrimary)
                .frame(width: 3)
                .clipShape(Capsule())

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(event.date, style: .time)
                    .font(NudgeFont.callout())
                    .foregroundStyle(Color.nudgeTertiary)
            }

            Spacer()

            if event.isGoogleEvent {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.nudgeTertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

struct UpcomingEventRow: View {
    let event: MacEvent

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 2) {
                Text(event.date, format: .dateTime.month(.abbreviated).day())
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.nudgeTertiary)
                Text(event.date, style: .time)
                    .font(NudgeFont.caption())
                    .foregroundStyle(Color.nudgeTertiary)
            }
            .frame(width: 50)

            Rectangle()
                .fill(event.isGoogleEvent ? Color.nudgeAccent : Color.nudgePrimary)
                .frame(width: 3, height: 36)
                .clipShape(Capsule())

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(NudgeFont.body())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let loc = event.location {
                    Text(loc)
                        .font(NudgeFont.callout())
                        .foregroundStyle(Color.nudgeTertiary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}
