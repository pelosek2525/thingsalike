import SwiftUI
import ThingsCore

struct ProjectContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    let project: Project

    @State private var isEditingTitle = false
    @State private var titleDraft = ""
    @State private var isEditingNotes = false
    @State private var notesDraft = ""
    @State private var editingHeadingId: UUID?
    @State private var headingTitleDraft = ""
    @State private var showTagsPopover = false
    @State private var showDeadlinePopover = false
    @State private var showWhenPopover = false
    @State private var dropTargetedHeadingId: UUID?

    @FocusState private var titleFocused: Bool
    @FocusState private var notesFocused: Bool
    @FocusState private var headingFocused: Bool

    private var allOpenProjectTodos: [TodoItem] {
        store.todos.filter { $0.projectId == project.id && !$0.isTrashed && !$0.isLogged }
    }

    private var filterTags: [Tag] {
        store.availableTags(forTodos: allOpenProjectTodos, extraTagIds: project.tagIds)
    }

    private var orderedIds: [UUID] {
        var ids = store.todos(inProject: project.id, headingId: nil, tagFilter: windowState.selectedTagFilterIds).map(\.id)
        for heading in store.headings(in: project.id) {
            ids.append(contentsOf: store.todos(inProject: project.id, headingId: heading.id, tagFilter: windowState.selectedTagFilterIds).map(\.id))
        }
        return ids
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header: Progress Pie + Title + Ellipsis
                HStack(alignment: .center, spacing: 11) {
                    ProgressPieView(
                        progress: store.projectProgress(projectId: project.id),
                        size: 23,
                        color: ThingsTheme.thingsBlue,
                        ringWidth: 2.0,
                        isCompleted: project.status == .completed
                    )

                    if isEditingTitle {
                        TextField("Project Title", text: $titleDraft)
                            .textFieldStyle(.plain)
                            .font(ThingsTheme.viewTitleFont())
                            .foregroundStyle(ThingsTheme.primaryText)
                            .focused($titleFocused)
                            .onSubmit {
                                store.updateProject(project.id) { $0.title = titleDraft.isEmpty ? "Untitled Project" : titleDraft }
                                isEditingTitle = false
                            }
                            .onExitCommand { isEditingTitle = false }
                    } else {
                        ListTitleHeader(title: project.title) {
                            titleDraft = project.title
                            isEditingTitle = true
                            titleFocused = true
                        }
                    }

                    Menu {
                        Button("Rename Project") {
                            titleDraft = project.title
                            isEditingTitle = true
                            titleFocused = true
                        }
                        Button("New Heading") {
                            let heading = store.createHeading(in: project.id, title: "New Heading")
                            editingHeadingId = heading.id
                            headingTitleDraft = heading.title
                            headingFocused = true
                        }
                        Button("Tags…") { showTagsPopover = true }
                        Button("When…") { showWhenPopover = true }
                        Button("Deadline…") { showDeadlinePopover = true }
                        Divider()
                        Button("Log Completed Items") { store.logCompletedItems() }
                        Button("Complete Project") { store.completeProject(project.id) }
                        Divider()
                        Button("Delete Project", role: .destructive) {
                            store.trashProject(project.id)
                            windowState.navigate(to: .smartList(.today))
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 6)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .popover(isPresented: $showTagsPopover) {
                        TagPickerPopover(selectedTagIds: Set(project.tagIds)) { tagId in
                            store.updateProject(project.id) { proj in
                                if proj.tagIds.contains(tagId) {
                                    proj.tagIds.removeAll { $0 == tagId }
                                } else {
                                    proj.tagIds.append(tagId)
                                }
                            }
                        }
                    }
                    .popover(isPresented: $showWhenPopover) {
                        JumpStartPopover(
                            currentSchedule: project.schedule,
                            currentReminder: nil,
                            onApply: { sched, _, _ in
                                store.updateProject(project.id) { $0.schedule = sched }
                            },
                            onDismiss: { showWhenPopover = false }
                        )
                    }
                    .popover(isPresented: $showDeadlinePopover) {
                        DeadlinePopover(currentDeadline: project.deadline, onSelect: { date in
                            store.updateProject(project.id) { $0.deadline = date }
                        }, onDismiss: { showDeadlinePopover = false })
                    }

                    Spacer()
                }
                .padding(.top, 12)

                // Project Notes (Markdown supported, click to edit)
                Group {
                    if isEditingNotes {
                        TextEditor(text: $notesDraft)
                            .font(ThingsTheme.projectNotesFont())
                            .foregroundStyle(ThingsTheme.primaryText)
                            .scrollContentBackground(.hidden)
                            .scrollDisabled(true)
                            .frame(minHeight: 44)
                            .focused($notesFocused)
                            .onChange(of: notesDraft) { _, newValue in
                                store.updateProject(project.id) { $0.notes = newValue }
                            }
                            .onExitCommand { isEditingNotes = false }
                    } else if !project.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        MarkdownTextView(project.notes, font: ThingsTheme.projectNotesFont(), color: ThingsTheme.primaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                notesDraft = project.notes
                                isEditingNotes = true
                                notesFocused = true
                            }
                    } else {
                        Text("Notes")
                            .font(ThingsTheme.projectNotesFont())
                            .foregroundStyle(ThingsTheme.tertiaryText)
                            .onTapGesture {
                                notesDraft = ""
                                isEditingNotes = true
                                notesFocused = true
                            }
                    }
                }
                .padding(.top, 10)
                .padding(.trailing, 40)

                // Tag Filter Bar ("All  Important  Diane  ...")
                if !filterTags.isEmpty {
                    TagFilterBar(tags: filterTags) {
                        showTagsPopover = true
                    }
                    .padding(.top, 26)
                }

                // Unheaded To-Dos
                let unheaded = store.todos(inProject: project.id, headingId: nil, tagFilter: windowState.selectedTagFilterIds)
                if !unheaded.isEmpty {
                    VStack(spacing: 1) {
                        ForEach(unheaded) { todo in
                            TodoRowContainer(
                                todo: todo,
                                orderedIds: orderedIds,
                                showParentSubtitle: false,
                                showScheduleIndicator: true,
                                onDropBefore: { draggedId in
                                    store.reorderTodo(draggedId: draggedId, before: todo.id, inHeading: nil, inProject: project.id)
                                }
                            )
                        }
                    }
                    .padding(.top, 20)
                }

                // Headings & their tasks
                let projectHeadings = store.headings(in: project.id)
                ForEach(projectHeadings) { heading in
                    headingSection(heading)
                }

                // Logged Items Toggle
                let logged = store.loggedTodos(inProject: project.id)
                if !logged.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                windowState.showLoggedInProject.toggle()
                            }
                        } label: {
                            Text(windowState.showLoggedInProject ? "Hide logged items" : "Show \(logged.count) logged item\(logged.count == 1 ? "" : "s")")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(ThingsTheme.secondaryText)
                        }
                        .buttonStyle(.plain)

                        if windowState.showLoggedInProject {
                            VStack(spacing: 1) {
                                ForEach(logged) { todo in
                                    TodoRowContainer(
                                        todo: todo,
                                        orderedIds: logged.map(\.id),
                                        showParentSubtitle: false,
                                        showScheduleIndicator: false,
                                        showCompletionDate: true
                                    )
                                }
                            }
                        }
                    }
                    .padding(.top, 26)
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .padding(.bottom, 24)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
        .onChange(of: windowState.focusTitleOfHeadingId) { _, newId in
            if let newId, let heading = store.heading(by: newId), heading.projectId == project.id {
                editingHeadingId = newId
                headingTitleDraft = heading.title
                headingFocused = true
                windowState.focusTitleOfHeadingId = nil
            }
        }
        .onTapGesture {
            if isEditingNotes { isEditingNotes = false }
            if isEditingTitle { isEditingTitle = false }
            if editingHeadingId != nil { editingHeadingId = nil }
        }
    }

    private func headingSection(_ heading: Heading) -> some View {
        let headingTodos = store.todos(inProject: project.id, headingId: heading.id, tagFilter: windowState.selectedTagFilterIds)
        let isDropTarget = dropTargetedHeadingId == heading.id

        return VStack(alignment: .leading, spacing: 0) {
            // Heading Title + Ellipsis + Hairline Divider (1:1 screenshot)
            HStack(alignment: .center) {
                if editingHeadingId == heading.id {
                    TextField("Heading", text: $headingTitleDraft)
                        .textFieldStyle(.plain)
                        .font(ThingsTheme.headingFont())
                        .foregroundStyle(ThingsTheme.thingsBlue)
                        .focused($headingFocused)
                        .onSubmit {
                            store.updateHeading(heading.id, title: headingTitleDraft.isEmpty ? "Untitled" : headingTitleDraft)
                            editingHeadingId = nil
                        }
                        .onExitCommand { editingHeadingId = nil }
                } else {
                    Text(heading.title)
                        .font(ThingsTheme.headingFont())
                        .foregroundStyle(ThingsTheme.thingsBlue)
                        .onTapGesture(count: 2) {
                            editingHeadingId = heading.id
                            headingTitleDraft = heading.title
                            headingFocused = true
                        }
                }

                Spacer()

                Menu {
                    Button("New To-Do Under Heading") {
                        let todo = store.createTodo(schedule: .anytime, projectId: project.id, headingId: heading.id)
                        windowState.expandedTodoId = todo.id
                        windowState.focusTitleOfTodoId = todo.id
                    }
                    Button("Rename Heading") {
                        editingHeadingId = heading.id
                        headingTitleDraft = heading.title
                        headingFocused = true
                    }
                    Button("Archive Heading") {
                        store.archiveHeading(heading.id)
                    }
                    Divider()
                    Button("Delete Heading (Keep To-Dos)") {
                        store.deleteHeading(heading.id, deleteTasks: false)
                    }
                    Button("Delete Heading and To-Dos", role: .destructive) {
                        store.deleteHeading(heading.id, deleteTasks: true)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ThingsTheme.thingsBlue)
                        .padding(.horizontal, 4)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 24)
            }
            .padding(.top, 26)
            .padding(.bottom, 6)
            .draggable("heading:\(heading.id.uuidString)")
            .dropDestination(for: String.self) { items, _ in
                guard let payload = items.first else { return false }
                if payload == "magic-plus" {
                    let todo = store.createTodo(schedule: .anytime, projectId: project.id, headingId: heading.id)
                    windowState.expandedTodoId = todo.id
                    windowState.focusTitleOfTodoId = todo.id
                    return true
                }
                if payload.hasPrefix("heading:"),
                   let draggedHeadingId = UUID(uuidString: String(payload.dropFirst(8))) {
                    store.reorderHeading(draggedId: draggedHeadingId, before: heading.id, in: project.id)
                    return true
                }
                if payload.hasPrefix("todo:"),
                   let draggedTodoId = UUID(uuidString: String(payload.dropFirst(5))) {
                    store.moveTodoToHeading(todoId: draggedTodoId, headingId: heading.id, projectId: project.id)
                    return true
                }
                return false
            } isTargeted: { targeted in
                dropTargetedHeadingId = targeted ? heading.id : (dropTargetedHeadingId == heading.id ? nil : dropTargetedHeadingId)
            }

            Rectangle()
                .fill(isDropTarget ? ThingsTheme.thingsBlue : ThingsTheme.hairline)
                .frame(height: isDropTarget ? 2 : 1)
                .padding(.bottom, 8)

            // Tasks inside heading
            VStack(spacing: 1) {
                ForEach(headingTodos) { todo in
                    TodoRowContainer(
                        todo: todo,
                        orderedIds: orderedIds,
                        showParentSubtitle: false,
                        showScheduleIndicator: true,
                        onDropBefore: { draggedId in
                            store.reorderTodo(draggedId: draggedId, before: todo.id, inHeading: heading.id, inProject: project.id)
                        }
                    )
                }
            }
        }
    }
}

// MARK: - Reusable Tag Filter Bar ("All  Important  Diane  ...")

struct TagFilterBar: View {
    @Environment(WindowState.self) private var windowState
    let tags: [Tag]
    var onMore: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Button {
                windowState.selectedTagFilterIds = []
            } label: {
                TagOutlinePill(name: "All", isSelected: windowState.selectedTagFilterIds.isEmpty, isFilterPill: true)
            }
            .buttonStyle(.plain)

            ForEach(tags) { tag in
                let isSelected = windowState.selectedTagFilterIds.contains(tag.id)
                Button {
                    if isSelected {
                        windowState.selectedTagFilterIds.remove(tag.id)
                    } else {
                        windowState.selectedTagFilterIds.insert(tag.id)
                    }
                } label: {
                    TagOutlinePill(name: tag.name, isSelected: isSelected, isFilterPill: true)
                }
                .buttonStyle(.plain)
            }

            if let onMore {
                Button(action: onMore) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ThingsTheme.secondaryText)
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
    }
}

// MARK: - List Title Header (supports click-to-switch list in Slim Mode)

struct ListTitleHeader: View {
    @Environment(WindowState.self) private var windowState
    let title: String
    var onDoubleClick: (() -> Void)? = nil

    var body: some View {
        @Bindable var ws = windowState

        Text(title)
            .font(ThingsTheme.viewTitleFont())
            .foregroundStyle(ThingsTheme.primaryText)
            .onTapGesture(count: 2) {
                onDoubleClick?()
            }
            .onTapGesture(count: 1) {
                if windowState.isSlimMode {
                    ws.showListSwitcherPopover = true
                }
            }
            .popover(isPresented: $ws.showListSwitcherPopover, arrowEdge: .bottom) {
                MovePopover(onSelect: { dest in
                    switch dest {
                    case .inbox: windowState.navigate(to: .smartList(.inbox))
                    case .area(let aid): windowState.navigate(to: .area(aid))
                    case .project(let pid): windowState.navigate(to: .project(pid))
                    case .heading(let pid, _): windowState.navigate(to: .project(pid))
                    }
                }, onDismiss: { ws.showListSwitcherPopover = false })
            }
    }
}
