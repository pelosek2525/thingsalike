import SwiftUI
import AppKit
import ThingsCore

/// Crisp elevated white paper card matching Things 3's unfolded to-do editor.
struct TodoExpandedCardView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    let todo: TodoItem

    @State private var titleDraft: String
    @State private var notesDraft: String
    @State private var newChecklistDraft = ""
    @State private var showChecklistInput = false
    @State private var showWhenPopover = false
    @State private var showTagsPopover = false
    @State private var showDeadlinePopover = false
    @State private var showRepeatPopover = false
    @State private var showMovePopover = false

    @FocusState private var titleFocused: Bool
    @FocusState private var checklistInputFocused: Bool

    init(todo: TodoItem) {
        self.todo = todo
        _titleDraft = State(initialValue: todo.title)
        _notesDraft = State(initialValue: todo.notes)
        _showChecklistInput = State(initialValue: !todo.checklist.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Title Row
            HStack(alignment: .top, spacing: 9) {
                ThingsCheckbox(
                    status: todo.status,
                    isSomeday: todo.schedule.isSomeday,
                    size: 14.5
                ) {
                    commitEdits()
                    store.toggleComplete(todo.id)
                }
                .padding(.top, 2)

                TextField("New To-Do", text: $titleDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(ThingsTheme.primaryText)
                    .focused($titleFocused)
                    .onChange(of: titleDraft) { _, newValue in
                        if newValue != todo.title {
                            store.updateTodo(todo.id) { $0.title = newValue }
                        }
                    }
                    .onSubmit {
                        collapse()
                    }

                Spacer(minLength: 4)

                Button {
                    collapse()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ThingsTheme.tertiaryText)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
            }

            // Notes Editor
            TextEditor(text: $notesDraft)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(ThingsTheme.primaryText)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .frame(minHeight: 38)
                .padding(.leading, 21)
                .overlay(alignment: .topLeading) {
                    if notesDraft.isEmpty {
                        Text("Notes")
                            .font(.system(size: 13.5))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                            .padding(.leading, 26)
                            .padding(.top, 1)
                            .allowsHitTesting(false)
                    }
                }
                .onChange(of: notesDraft) { _, newValue in
                    if newValue != todo.notes {
                        store.updateTodo(todo.id) { $0.notes = newValue }
                    }
                }

            // Checklist Section
            if showChecklistInput || !todo.checklist.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(todo.checklist.sorted { $0.sortOrder < $1.sortOrder }) { item in
                        HStack(spacing: 7) {
                            Button {
                                store.toggleChecklistItem(todoId: todo.id, itemId: item.id)
                            } label: {
                                ZStack {
                                    Circle()
                                        .strokeBorder(item.isCompleted ? ThingsTheme.thingsBlue : ThingsTheme.checkboxBorder, lineWidth: 1.2)
                                        .frame(width: 12, height: 12)
                                    if item.isCompleted {
                                        Circle()
                                            .fill(ThingsTheme.thingsBlue)
                                            .frame(width: 6, height: 6)
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            TextField(
                                "Checklist item",
                                text: Binding(
                                    get: { item.title },
                                    set: { store.updateChecklistItem(todoId: todo.id, itemId: item.id, title: $0) }
                                )
                            )
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .foregroundStyle(item.isCompleted ? ThingsTheme.secondaryText : ThingsTheme.primaryText)
                            .strikethrough(item.isCompleted)

                            Button {
                                store.deleteChecklistItem(todoId: todo.id, itemId: item.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9))
                                    .foregroundStyle(ThingsTheme.tertiaryText)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 7) {
                        Circle()
                            .strokeBorder(ThingsTheme.checkboxBorder.opacity(0.6), lineWidth: 1.1)
                            .frame(width: 12, height: 12)

                        TextField("Add checklist item…", text: $newChecklistDraft)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .foregroundStyle(ThingsTheme.primaryText)
                            .focused($checklistInputFocused)
                            .onSubmit {
                                let trimmed = newChecklistDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                if trimmed.contains("\n") {
                                    store.appendChecklistFromPastedText(trimmed, to: todo.id)
                                } else {
                                    store.addChecklistItem(to: todo.id, title: trimmed)
                                }
                                newChecklistDraft = ""
                            }

                        if let clip = NSPasteboard.general.string(forType: .string), clip.contains("\n") {
                            Button("Paste List") {
                                store.appendChecklistFromPastedText(clip, to: todo.id)
                            }
                            .font(.system(size: 10.5))
                            .foregroundStyle(ThingsTheme.thingsBlue)
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.leading, 24)
            }

            // Metadata Chips & Bottom-right Action Toolbar
            HStack(alignment: .center, spacing: 6) {
                // Active Metadata Chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if !todo.schedule.isAnytime && !todo.schedule.isInbox {
                            metaChip(
                                label: NaturalDateParser.formatLabel(schedule: todo.schedule, reminder: todo.reminderTime, referenceDate: store.now),
                                icon: todo.schedule.isEvening ? "moon.fill" : (todo.schedule.isSomeday ? "archivebox.fill" : (todo.schedule.isToday ? "star.fill" : "calendar")),
                                iconColor: todo.schedule.isEvening ? ThingsTheme.eveningMoon : (todo.schedule.isSomeday ? ThingsTheme.somedayOlive : (todo.schedule.isToday ? ThingsTheme.todayYellow : ThingsTheme.upcomingPink))
                            ) {
                                store.batchSchedule([todo.id], schedule: .anytime, reminderTime: nil, updateReminder: true)
                            }
                        }

                        if let rule = todo.repeatRule {
                            metaChip(label: rule.summary, icon: "repeat", iconColor: ThingsTheme.secondaryText) {
                                store.updateTodo(todo.id) { $0.repeatRule = nil }
                            }
                        }

                        if let deadline = todo.deadline {
                            let isUrgent = todo.isDeadlineDueTodayOrOverdue(referenceDate: store.now)
                            metaChip(
                                label: "Deadline: \(ThingsTheme.shortMonthDayFormatter.string(from: deadline))",
                                icon: "flag.fill",
                                iconColor: isUrgent ? ThingsTheme.upcomingPink : ThingsTheme.secondaryText
                            ) {
                                store.batchSetDeadline([todo.id], deadline: nil)
                            }
                        }

                        ForEach(todo.tagIds.compactMap { store.tag(by: $0) }) { tag in
                            TagOutlinePill(name: tag.name) {
                                store.batchToggleTag([todo.id], tagId: tag.id)
                            }
                        }
                    }
                }
                .padding(.leading, 22)

                Spacer(minLength: 4)

                // Subtle Corner Icons (Things 3 signature minimal card footer)
                HStack(spacing: 4) {
                    cardIconButton("calendar", help: "When (⌘S)") {
                        showWhenPopover = true
                    }
                    .popover(isPresented: $showWhenPopover) {
                        JumpStartPopover(
                            currentSchedule: todo.schedule,
                            currentReminder: todo.reminderTime,
                            onApply: { sched, rem, updateRem in
                                store.batchSchedule([todo.id], schedule: sched, reminderTime: rem, updateReminder: updateRem)
                            },
                            onDismiss: { showWhenPopover = false }
                        )
                    }

                    cardIconButton("tag", help: "Tags (⌘⇧T)") {
                        showTagsPopover = true
                    }
                    .popover(isPresented: $showTagsPopover) {
                        TagPickerPopover(selectedTagIds: Set(todo.tagIds)) { tagId in
                            store.batchToggleTag([todo.id], tagId: tagId)
                        }
                    }

                    cardIconButton("checklist", help: "Checklist") {
                        showChecklistInput = true
                        checklistInputFocused = true
                    }

                    cardIconButton("flag", help: "Deadline (⌘⇧D)") {
                        showDeadlinePopover = true
                    }
                    .popover(isPresented: $showDeadlinePopover) {
                        DeadlinePopover(currentDeadline: todo.deadline, onSelect: { date in
                            store.batchSetDeadline([todo.id], deadline: date)
                        }, onDismiss: { showDeadlinePopover = false })
                    }

                    cardIconButton("repeat", help: "Repeat") {
                        showRepeatPopover = true
                    }
                    .popover(isPresented: $showRepeatPopover) {
                        RepeatPopover(currentRule: todo.repeatRule, onApply: { rule in
                            store.updateTodo(todo.id) { $0.repeatRule = rule }
                        }, onDismiss: { showRepeatPopover = false })
                    }

                    Menu {
                        Button("Move…") { showMovePopover = true }
                        Button("Duplicate") { _ = store.duplicateTodos([todo.id]) }
                        Button("Mark as Canceled") { store.setTodoStatus(todo.id, status: .canceled) }
                        Divider()
                        Button("Delete", role: .destructive) {
                            store.trashTodos([todo.id])
                            windowState.expandedTodoId = nil
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12))
                            .foregroundStyle(ThingsTheme.secondaryText)
                            .frame(width: 22, height: 22)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 22, height: 22)
                    .popover(isPresented: $showMovePopover) {
                        MovePopover(onSelect: { dest in
                            store.batchMove([todo.id], to: dest)
                        }, onDismiss: { showMovePopover = false })
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(ThingsTheme.cardBackground)
                .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 2)
                .shadow(color: Color.black.opacity(0.04), radius: 1.5, x: 0, y: 0.5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(ThingsTheme.cardBorder, lineWidth: 0.75)
        )
        .onAppear {
            if windowState.focusTitleOfTodoId == todo.id || todo.title.isEmpty {
                titleFocused = true
                windowState.focusTitleOfTodoId = nil
            }
        }
        .onExitCommand {
            collapse()
        }
    }

    private func commitEdits() {
        if titleDraft != todo.title || notesDraft != todo.notes {
            store.updateTodo(todo.id) {
                $0.title = titleDraft
                $0.notes = notesDraft
            }
        }
    }

    private func collapse() {
        commitEdits()
        withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
            windowState.expandedTodoId = nil
        }
    }

    private func cardIconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func metaChip(label: String, icon: String, iconColor: Color, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(iconColor)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ThingsTheme.primaryText)
                .lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(ThingsTheme.tertiaryText)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(ThingsTheme.calendarBoxBackground)
        )
    }
}
