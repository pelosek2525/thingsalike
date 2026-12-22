import SwiftUI
import ThingsCore

struct TodayContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    @State private var isEveningDropTarget = false

    private var daytimeTodos: [TodoItem] {
        store.todayDaytimeTodos(tagFilter: windowState.selectedTagFilterIds)
    }

    private var eveningTodos: [TodoItem] {
        store.todayEveningTodos(tagFilter: windowState.selectedTagFilterIds)
    }

    private var allTodayIds: [UUID] {
        (daytimeTodos + eveningTodos).map(\.id)
    }

    private var todayCalendarEvents: [CalendarEventItem] {
        store.calendarEvents(on: store.now)
    }

    private var filterTags: [Tag] {
        store.availableTags(forTodos: store.todayDaytimeTodos() + store.todayEveningTodos())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(spacing: 10) {
                    SmartListIcon(.today, size: 22)
                    ListTitleHeader(title: "Today")
                    Spacer()
                }
                .padding(.top, 12)

                if !filterTags.isEmpty {
                    TagFilterBar(tags: filterTags)
                        .padding(.top, 16)
                }

                // Calendar Events Box (1:1 match to screenshot)
                if store.settings.showCalendarEvents && !todayCalendarEvents.isEmpty {
                    CalendarEventsBox(events: todayCalendarEvents)
                        .padding(.top, 18)
                }

                // Daytime To-Dos
                VStack(spacing: 1) {
                    ForEach(daytimeTodos) { todo in
                        TodoRowContainer(
                            todo: todo,
                            orderedIds: allTodayIds,
                            showParentSubtitle: true,
                            showScheduleIndicator: false,
                            onDropBefore: { draggedId in
                                store.batchSchedule([draggedId], schedule: .today)
                                store.reorderTodo(draggedId: draggedId, before: todo.id, inHeading: todo.headingId, inProject: todo.projectId)
                            }
                        )
                    }
                }
                .padding(.top, 18)

                // This Evening Section (always visible if items exist or drop target hovered)
                if !eveningTodos.isEmpty || isEveningDropTarget {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 7) {
                            EveningMoonIcon(size: 13.5)
                            Text("This Evening")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(ThingsTheme.primaryText)
                            Spacer()
                        }
                        .padding(.top, 26)
                        .padding(.bottom, 6)

                        Rectangle()
                            .fill(isEveningDropTarget ? ThingsTheme.eveningMoon : ThingsTheme.hairline)
                            .frame(height: isEveningDropTarget ? 2 : 1)
                            .padding(.bottom, 8)

                        VStack(spacing: 1) {
                            ForEach(eveningTodos) { todo in
                                TodoRowContainer(
                                    todo: todo,
                                    orderedIds: allTodayIds,
                                    showParentSubtitle: true,
                                    showScheduleIndicator: false
                                )
                            }
                        }
                    }
                    .dropDestination(for: String.self) { items, _ in
                        guard let payload = items.first,
                              payload.hasPrefix("todo:"),
                              let draggedId = UUID(uuidString: String(payload.dropFirst(5))) else { return false }
                        store.batchSchedule([draggedId], schedule: .evening)
                        return true
                    } isTargeted: { targeted in
                        isEveningDropTarget = targeted
                    }
                } else {
                    // Subtle invisible drop zone to drag any Today task into This Evening
                    Color.clear
                        .frame(height: 60)
                        .dropDestination(for: String.self) { items, _ in
                            guard let payload = items.first,
                                  payload.hasPrefix("todo:"),
                                  let draggedId = UUID(uuidString: String(payload.dropFirst(5))) else { return false }
                            store.batchSchedule([draggedId], schedule: .evening)
                            return true
                        } isTargeted: { targeted in
                            isEveningDropTarget = targeted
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
}

/// Crisp gray rounded Calendar Events box matching Things 3 screenshot
struct CalendarEventsBox: View {
    let events: [CalendarEventItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 3.5) {
            ForEach(events) { event in
                if event.isAllDay {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(ThingsTheme.color(fromHex: event.colorHex))
                            .frame(width: 2.5, height: 12)
                        Text(event.title)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(ThingsTheme.secondaryText)
                        Spacer()
                    }
                } else {
                    HStack(spacing: 6) {
                        Text(ThingsTheme.timeFormatter.string(from: event.startDate))
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(ThingsTheme.color(fromHex: event.colorHex))
                            .monospacedDigit()
                        Text(event.title)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(ThingsTheme.secondaryText)
                        Spacer()
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ThingsTheme.calendarBoxBackground)
        )
    }
}
