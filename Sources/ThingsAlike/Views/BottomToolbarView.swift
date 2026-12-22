import SwiftUI
import ThingsCore

/// Bottom hairline action bar matching the screenshot: +, +Heading, Calendar, Move (→), Search (🔍)
struct BottomToolbarView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    private var isProjectSelected: UUID? {
        if case .project(let pid) = windowState.selection { return pid }
        return nil
    }

    private var hasSelection: Bool {
        !windowState.selectedTodoIds.isEmpty
    }

    var body: some View {
        @Bindable var ws = windowState

        VStack(spacing: 0) {
            Rectangle()
                .fill(ThingsTheme.hairline)
                .frame(height: 1)

            HStack(spacing: 42) {
                // Magic Plus: click to add, drag onto any list/heading/sidebar row to insert
                toolbarButton(help: "New To-Do (⌘N) — or drag to insert") {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(ThingsTheme.toolbarIcon)
                } action: {
                    let item = store.createTodoForSelection(windowState.selection)
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                        windowState.selectedTodoIds = [item.id]
                        windowState.expandedTodoId = item.id
                        windowState.focusTitleOfTodoId = item.id
                    }
                }
                .draggable("magic-plus")

                // New Heading (enabled in Project views)
                toolbarButton(help: "New Heading (⌘⇧N)") {
                    HeadingToolbarGlyph(
                        size: 16,
                        color: isProjectSelected != nil ? ThingsTheme.toolbarIcon : ThingsTheme.toolbarIcon.opacity(0.35)
                    )
                } action: {
                    if let projectId = isProjectSelected {
                        let heading = store.createHeading(in: projectId, title: "New Heading")
                        windowState.focusTitleOfHeadingId = heading.id
                    }
                }
                .disabled(isProjectSelected == nil)

                // When / Jump Start
                toolbarButton(help: "When (⌘S)") {
                    Image(systemName: "calendar")
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundStyle(hasSelection ? ThingsTheme.toolbarIcon : ThingsTheme.toolbarIcon.opacity(0.45))
                } action: {
                    ws.showWhenPopoverForSelection = true
                }
                .disabled(!hasSelection)
                .popover(isPresented: $ws.showWhenPopoverForSelection, arrowEdge: .top) {
                    let first = windowState.selectedTodoIds.first.flatMap { store.todo(by: $0) }
                    JumpStartPopover(
                        currentSchedule: first?.schedule ?? .anytime,
                        currentReminder: first?.reminderTime,
                        onApply: { sched, rem, updateRem in
                            store.batchSchedule(windowState.selectedTodoIds, schedule: sched, reminderTime: rem, updateReminder: updateRem)
                        },
                        onDismiss: { ws.showWhenPopoverForSelection = false }
                    )
                }

                // Move (→)
                toolbarButton(help: "Move (⌘⇧M)") {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundStyle(hasSelection ? ThingsTheme.toolbarIcon : ThingsTheme.toolbarIcon.opacity(0.45))
                } action: {
                    ws.showMovePopoverForSelection = true
                }
                .disabled(!hasSelection)
                .popover(isPresented: $ws.showMovePopoverForSelection, arrowEdge: .top) {
                    MovePopover(onSelect: { dest in
                        store.batchMove(windowState.selectedTodoIds, to: dest)
                    }, onDismiss: { ws.showMovePopoverForSelection = false })
                }

                // Quick Find (🔍)
                toolbarButton(help: "Quick Find (⌘F)") {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14.5, weight: .regular))
                        .foregroundStyle(ThingsTheme.toolbarIcon)
                } action: {
                    windowState.openQuickFind()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(ThingsTheme.canvasBackground)
            .popover(isPresented: $ws.showDeadlinePopoverForSelection, arrowEdge: .top) {
                let first = windowState.selectedTodoIds.first.flatMap { store.todo(by: $0) }
                DeadlinePopover(
                    currentDeadline: first?.deadline,
                    onSelect: { date in
                        store.batchSetDeadline(windowState.selectedTodoIds, deadline: date)
                    },
                    onDismiss: { ws.showDeadlinePopoverForSelection = false }
                )
            }
            .popover(isPresented: $ws.showTagsPopoverForSelection, arrowEdge: .top) {
                let first = windowState.selectedTodoIds.first.flatMap { store.todo(by: $0) }
                TagPickerPopover(selectedTagIds: Set(first?.tagIds ?? [])) { tagId in
                    store.batchToggleTag(windowState.selectedTodoIds, tagId: tagId)
                }
            }
        }
    }

    private func toolbarButton<Label: View>(help: String, @ViewBuilder label: () -> Label, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label()
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
