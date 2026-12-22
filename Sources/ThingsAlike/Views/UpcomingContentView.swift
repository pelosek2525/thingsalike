import SwiftUI
import ThingsCore

struct UpcomingContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    @State private var dropTargetedDay: Date?

    private let calendar = Calendar.current

    private var nextSevenDays: [Date] {
        let start = calendar.startOfDay(for: store.now)
        return (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private var futureTodos: [TodoItem] {
        let cutoff = calendar.date(byAdding: .day, value: 8, to: calendar.startOfDay(for: store.now)) ?? store.now
        return store.todos.filter { todo in
            guard todo.isOpen, let d = todo.schedule.scheduledDate else { return false }
            return calendar.startOfDay(for: d) >= cutoff
        }
        .sorted { ($0.schedule.scheduledDate ?? .distantFuture) < ($1.schedule.scheduledDate ?? .distantFuture) }
    }

    private var virtualOccurrences: [VirtualUpcomingItem] {
        store.virtualUpcomingOccurrences(horizonDays: 60)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SmartListIcon(.upcoming, size: 22)
                    ListTitleHeader(title: "Upcoming")
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 10)

                // Next 7 days individually
                ForEach(nextSevenDays, id: \.self) { day in
                    daySection(day)
                }

                // Later scheduled items grouped by month
                if !futureTodos.isEmpty {
                    let grouped = Dictionary(grouping: futureTodos) { todo -> String in
                        guard let d = todo.schedule.scheduledDate else { return "Later" }
                        return ThingsTheme.monthYearFormatter.string(from: d)
                    }
                    ForEach(grouped.keys.sorted(), id: \.self) { month in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(month)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(ThingsTheme.primaryText)
                                .padding(.top, 26)
                                .padding(.bottom, 6)
                            Rectangle()
                                .fill(ThingsTheme.hairline)
                                .frame(height: 1)
                                .padding(.bottom, 6)
                            let items = grouped[month] ?? []
                            ForEach(items) { todo in
                                TodoRowContainer(
                                    todo: todo,
                                    orderedIds: items.map(\.id),
                                    showParentSubtitle: true,
                                    showScheduleIndicator: true
                                )
                            }
                        }
                    }
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .padding(.bottom, 24)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }

    private func daySection(_ day: Date) -> some View {
        let dayTodos = store.upcomingTodos(on: day)
        let dayDeadlines = store.deadlines(on: day)
        let dayEvents = store.settings.showCalendarEvents ? store.calendarEvents(on: day) : []
        let dayRepeats = virtualOccurrences.filter { calendar.isDate($0.date, inSameDayAs: day) }
        let isDrop = dropTargetedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let isTomorrow = calendar.isDateInTomorrow(day)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(ThingsTheme.dayNumberFormatter.string(from: day))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(ThingsTheme.primaryText)
                    .monospacedDigit()
                Text(isTomorrow ? "Tomorrow" : ThingsTheme.weekdayFormatter.string(from: day))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ThingsTheme.secondaryText)
                Spacer()
            }
            .padding(.top, 22)
            .padding(.bottom, 5)

            Rectangle()
                .fill(isDrop ? ThingsTheme.thingsBlue : ThingsTheme.hairline)
                .frame(height: isDrop ? 2 : 1)
                .padding(.bottom, 6)

            if !dayEvents.isEmpty {
                CalendarEventsBox(events: dayEvents)
                    .padding(.vertical, 4)
            }

            VStack(spacing: 1) {
                ForEach(dayTodos) { todo in
                    TodoRowContainer(
                        todo: todo,
                        orderedIds: dayTodos.map(\.id),
                        showParentSubtitle: true,
                        showScheduleIndicator: false
                    )
                }

                // Virtual repeating occurrences
                ForEach(dayRepeats) { occ in
                    HStack(spacing: 8) {
                        Image(systemName: "repeat")
                            .font(.system(size: 11))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                            .frame(width: 14)
                        Text(occ.title)
                            .font(ThingsTheme.todoTitleFont())
                            .foregroundStyle(ThingsTheme.secondaryText)
                        if let pid = occ.projectId, let proj = store.project(by: pid) {
                            Text(proj.title)
                                .font(ThingsTheme.subtitleFont())
                                .foregroundStyle(ThingsTheme.tertiaryText)
                        }
                        Spacer()
                    }
                    .padding(.leading, 4)
                    .padding(.vertical, 4)
                }

                // Deadlines falling on this day (not already scheduled on this day)
                ForEach(dayDeadlines) { todo in
                    HStack(spacing: 8) {
                        Image(systemName: "flag.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(ThingsTheme.upcomingPink)
                            .frame(width: 14)
                        Text(todo.title)
                            .font(ThingsTheme.todoTitleFont())
                            .foregroundStyle(ThingsTheme.primaryText)
                        Text("Deadline")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(ThingsTheme.upcomingPink)
                        Spacer()
                    }
                    .padding(.leading, 4)
                    .padding(.vertical, 4)
                    .onTapGesture {
                        windowState.selectedTodoIds = [todo.id]
                    }
                }
            }
            .frame(minHeight: 10, alignment: .leading)
        }
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { items, _ in
            guard let payload = items.first else { return false }
            if payload == "magic-plus" {
                let todo = store.createTodo(schedule: .date(day))
                windowState.expandedTodoId = todo.id
                windowState.focusTitleOfTodoId = todo.id
                return true
            }
            guard payload.hasPrefix("todo:"),
                  let draggedId = UUID(uuidString: String(payload.dropFirst(5))) else { return false }
            store.batchSchedule([draggedId], schedule: .date(day))
            return true
        } isTargeted: { targeted in
            dropTargetedDay = targeted ? day : (isDrop ? nil : dropTargetedDay)
        }
    }
}
