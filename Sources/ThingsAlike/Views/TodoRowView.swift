import SwiftUI
import ThingsCore

/// Renders a single to-do row, smoothly switching to TodoExpandedCardView when unfolded.
struct TodoRowContainer: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    let todo: TodoItem
    let orderedIds: [UUID]
    var showParentSubtitle: Bool = false
    var showScheduleIndicator: Bool = true
    var showCompletionDate: Bool = false
    var onDropBefore: ((UUID) -> Void)? = nil

    var body: some View {
        if windowState.expandedTodoId == todo.id {
            TodoExpandedCardView(todo: todo)
                .padding(.vertical, 6)
                .transition(.opacity.combined(with: .scale(scale: 0.99, anchor: .top)))
        } else {
            TodoCollapsedRowView(
                todo: todo,
                orderedIds: orderedIds,
                showParentSubtitle: showParentSubtitle,
                showScheduleIndicator: showScheduleIndicator,
                showCompletionDate: showCompletionDate,
                onDropBefore: onDropBefore
            )
        }
    }
}

private struct TodoCollapsedRowView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    let todo: TodoItem
    let orderedIds: [UUID]
    let showParentSubtitle: Bool
    let showScheduleIndicator: Bool
    let showCompletionDate: Bool
    let onDropBefore: ((UUID) -> Void)?

    @State private var isHovered = false
    @State private var showWhenPopover = false
    @State private var showMovePopover = false
    @State private var showTagPopover = false
    @State private var showDeadlinePopover = false
    @State private var isDropTarget = false

    private var isSelected: Bool {
        windowState.selectedTodoIds.contains(todo.id)
    }

    private var deadlineLabel: (text: String, isUrgent: Bool)? {
        guard let days = todo.daysUntilDeadline(referenceDate: store.now), let deadline = todo.deadline else {
            return nil
        }
        if days < 0 {
            let absDays = abs(days)
            return ("\(absDays)d ago", true)
        } else if days == 0 {
            return ("today", true)
        } else if days == 1 {
            return ("1 day left", false)
        } else if days <= 7 {
            return ("\(days) days left", false)
        } else {
            return (ThingsTheme.shortMonthDayFormatter.string(from: deadline), false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if isDropTarget {
                Rectangle()
                    .fill(ThingsTheme.thingsBlue)
                    .frame(height: 2)
                    .padding(.leading, 22)
            }

            HStack(alignment: showParentSubtitle && store.parentSubtitle(for: todo) != nil ? .top : .center, spacing: 0) {
                // Left-margin Jump Start hover button
                Button {
                    showWhenPopover = true
                } label: {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ThingsTheme.secondaryText)
                        .frame(width: 18, height: 18)
                        .opacity(isHovered ? 0.85 : 0)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showWhenPopover, arrowEdge: .leading) {
                    JumpStartPopover(
                        currentSchedule: todo.schedule,
                        currentReminder: todo.reminderTime,
                        onApply: { sched, rem, updateRem in
                            store.batchSchedule([todo.id], schedule: sched, reminderTime: rem, updateReminder: updateRem)
                        },
                        onDismiss: { showWhenPopover = false }
                    )
                }
                .offset(x: -4)

                // Checkbox
                ThingsCheckbox(
                    status: todo.status,
                    isSomeday: todo.schedule.isSomeday,
                    size: 13.5
                ) {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                        store.toggleComplete(todo.id)
                    }
                }
                .padding(.top, showParentSubtitle && store.parentSubtitle(for: todo) != nil ? 3 : 0)
                .padding(.trailing, 8)

                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(alignment: .center, spacing: 6) {
                        if showCompletionDate, let completedAt = todo.completedAt {
                            Text(ThingsTheme.shortMonthDayFormatter.string(from: completedAt))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(ThingsTheme.thingsBlue)
                                .monospacedDigit()
                        } else if showScheduleIndicator {
                            scheduleLeadingIndicator
                        }

                        Text(todo.title.isEmpty ? "New To-Do" : todo.title)
                            .font(ThingsTheme.todoTitleFont())
                            .foregroundStyle(
                                todo.status != .open
                                    ? ThingsTheme.secondaryText
                                    : (todo.title.isEmpty ? ThingsTheme.tertiaryText : ThingsTheme.primaryText)
                            )
                            .strikethrough(todo.status == .canceled)
                            .lineLimit(1)

                        if todo.hasNotes {
                            NotePageIndicator(size: 11)
                        }

                        if todo.hasChecklist {
                            ChecklistIndicator(size: 11)
                        }

                        if todo.repeatRule != nil {
                            Image(systemName: "repeat")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(ThingsTheme.tertiaryText)
                        }

                        if let reminder = todo.reminderTime, todo.isOpen {
                            HStack(spacing: 2) {
                                Image(systemName: "bell.fill")
                                    .font(.system(size: 8.5))
                                Text(ThingsTheme.timeFormatter.string(from: reminder))
                                    .font(.system(size: 10.5, weight: .medium))
                            }
                            .foregroundStyle(ThingsTheme.upcomingPink.opacity(0.9))
                        }

                        ForEach(todo.tagIds.compactMap { store.tag(by: $0) }) { tag in
                            TagOutlinePill(name: tag.name)
                        }

                        Spacer(minLength: 8)

                        if let info = deadlineLabel, todo.isOpen {
                            HStack(spacing: 3) {
                                Image(systemName: "flag.fill")
                                    .font(.system(size: 10))
                                Text(info.text)
                                    .font(.system(size: 11.5, weight: info.isUrgent ? .semibold : .regular))
                            }
                            .foregroundStyle(info.isUrgent ? ThingsTheme.upcomingPink : ThingsTheme.secondaryText)
                        }
                    }

                    if showParentSubtitle, let subtitle = store.parentSubtitle(for: todo) {
                        Text(subtitle)
                            .font(ThingsTheme.subtitleFont())
                            .foregroundStyle(ThingsTheme.secondaryText)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.leading, -18)
            .padding(.trailing, 8)
            .padding(.vertical, showParentSubtitle && store.parentSubtitle(for: todo) != nil ? 4.5 : 4.5)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isSelected ? ThingsTheme.todoSelection : (isHovered ? ThingsTheme.todoHover.opacity(0.55) : Color.clear))
                    .padding(.leading, -8)
            )
            .contentShape(Rectangle())
            .onHover { hovering in
                isHovered = hovering
            }
            .gesture(
                TapGesture(count: 2).onEnded {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                        windowState.selectedTodoIds = [todo.id]
                        windowState.expandedTodoId = todo.id
                    }
                }
            )
            .simultaneousGesture(
                TapGesture(count: 1).onEnded {
                    let flags = NSEvent.modifierFlags
                    if flags.contains(.command) {
                        windowState.toggleSelection(todo.id, extend: true, orderedIds: orderedIds)
                    } else if flags.contains(.shift) {
                        windowState.selectRange(to: todo.id, orderedIds: orderedIds)
                    } else {
                        windowState.selectedTodoIds = [todo.id]
                        windowState.lastSelectedTodoId = todo.id
                    }
                }
            )
            .draggable("todo:\(todo.id.uuidString)")
            .dropDestination(for: String.self) { items, _ in
                guard let payload = items.first,
                      payload.hasPrefix("todo:"),
                      let draggedId = UUID(uuidString: String(payload.dropFirst(5))),
                      draggedId != todo.id else { return false }
                onDropBefore?(draggedId)
                return true
            } isTargeted: { targeted in
                isDropTarget = targeted
            }
            .popover(isPresented: $showMovePopover) {
                MovePopover(onSelect: { dest in
                    store.batchMove(targetIds, to: dest)
                }, onDismiss: { showMovePopover = false })
            }
            .popover(isPresented: $showTagPopover) {
                TagPickerPopover(selectedTagIds: Set(todo.tagIds)) { tagId in
                    store.batchToggleTag(targetIds, tagId: tagId)
                }
            }
            .popover(isPresented: $showDeadlinePopover) {
                DeadlinePopover(currentDeadline: todo.deadline, onSelect: { date in
                    store.batchSetDeadline(targetIds, deadline: date)
                }, onDismiss: { showDeadlinePopover = false })
            }
            .contextMenu {
                contextMenuContent
            }
        }
    }

    private var targetIds: Set<UUID> {
        windowState.selectedTodoIds.contains(todo.id) ? windowState.selectedTodoIds : [todo.id]
    }

    @ViewBuilder
    private var scheduleLeadingIndicator: some View {
        switch todo.schedule {
        case .today:
            Image(systemName: "star.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(ThingsTheme.todayYellow)
        case .evening:
            EveningMoonIcon(size: 12)
        case .date(let date):
            if Calendar.current.isDateInToday(date) || Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: store.now) {
                Image(systemName: "star.fill")
                    .font(.system(size: 11.5))
                    .foregroundStyle(ThingsTheme.todayYellow)
            } else {
                ScheduleDateBadge(date)
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var contextMenuContent: some View {
        Button(todo.status == .open ? "Mark as Completed" : "Mark as Incomplete") {
            store.toggleComplete(todo.id)
        }
        Button("Mark as Canceled") {
            store.batchCancel(targetIds)
        }
        Divider()
        Button("Today") { store.batchSchedule(targetIds, schedule: .today) }
        Button("This Evening") { store.batchSchedule(targetIds, schedule: .evening) }
        Button("Anytime") { store.batchSchedule(targetIds, schedule: .anytime) }
        Button("Someday") { store.batchSchedule(targetIds, schedule: .someday) }
        Button("When…") { showWhenPopover = true }
        Button("Deadline…") { showDeadlinePopover = true }
        Divider()
        Button("Tags…") { showTagPopover = true }
        Button("Move…") { showMovePopover = true }
        Divider()
        Button("Duplicate") {
            let newIds = store.duplicateTodos(targetIds)
            windowState.selectedTodoIds = Set(newIds)
        }
        Button("Delete", role: .destructive) {
            store.trashTodos(targetIds)
            windowState.selectedTodoIds.subtract(targetIds)
        }
    }
}
