import SwiftUI
import ThingsCore

// MARK: - Inbox

struct InboxContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    private var items: [TodoItem] { store.inboxTodos() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SmartListIcon(.inbox, size: 22)
                    ListTitleHeader(title: "Inbox")
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 18)

                if items.isEmpty {
                    emptyHint(icon: .inbox, message: "Your Inbox is clear.")
                } else {
                    VStack(spacing: 1) {
                        ForEach(items) { todo in
                            TodoRowContainer(
                                todo: todo,
                                orderedIds: items.map(\.id),
                                showParentSubtitle: false,
                                showScheduleIndicator: false,
                                onDropBefore: { draggedId in
                                    store.reorderTodo(draggedId: draggedId, before: todo.id, inHeading: nil, inProject: nil)
                                }
                            )
                        }
                    }
                }
                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }
}

// MARK: - Anytime

struct AnytimeContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    private var allItems: [TodoItem] {
        store.anytimeTodos(tagFilter: windowState.selectedTagFilterIds)
    }

    private var filterTags: [Tag] {
        store.availableTags(forTodos: store.anytimeTodos())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SmartListIcon(.anytime, size: 22)
                    ListTitleHeader(title: "Anytime")
                    Spacer()
                }
                .padding(.top, 12)

                if !filterTags.isEmpty {
                    TagFilterBar(tags: filterTags)
                        .padding(.top, 16)
                }

                // Loose items (no project, no area)
                let loose = allItems.filter { $0.projectId == nil && $0.areaId == nil }
                if !loose.isEmpty {
                    VStack(spacing: 1) {
                        ForEach(loose) { todo in
                            TodoRowContainer(todo: todo, orderedIds: allItems.map(\.id))
                        }
                    }
                    .padding(.top, 18)
                }

                // Grouped by Project
                ForEach(store.projects.filter { !$0.isTrashed && $0.status == .open && !$0.schedule.isSomeday }) { project in
                    let pItems = allItems.filter { $0.projectId == project.id }
                    if !pItems.isEmpty {
                        sectionHeader(title: project.title, progress: store.projectProgress(projectId: project.id)) {
                            windowState.navigate(to: .project(project.id))
                        }
                        VStack(spacing: 1) {
                            ForEach(pItems) { todo in
                                TodoRowContainer(todo: todo, orderedIds: allItems.map(\.id))
                            }
                        }
                    }
                }

                // Grouped by Area (standalone tasks)
                ForEach(store.sortedAreas()) { area in
                    let aItems = allItems.filter { $0.projectId == nil && $0.areaId == area.id }
                    if !aItems.isEmpty {
                        areaHeader(title: area.title) {
                            windowState.navigate(to: .area(area.id))
                        }
                        VStack(spacing: 1) {
                            ForEach(aItems) { todo in
                                TodoRowContainer(todo: todo, orderedIds: allItems.map(\.id))
                            }
                        }
                    }
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }

    private func sectionHeader(title: String, progress: Double, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Button(action: action) {
                HStack(spacing: 7) {
                    ProgressPieView(progress: progress, size: 13.5, color: ThingsTheme.thingsBlue)
                    Text(title)
                        .font(ThingsTheme.headingFont())
                        .foregroundStyle(ThingsTheme.primaryText)
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 24)
            Rectangle().fill(ThingsTheme.hairline).frame(height: 1).padding(.bottom, 6)
        }
    }

    private func areaHeader(title: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Button(action: action) {
                HStack(spacing: 7) {
                    AreaCubeIcon(size: 13.5)
                    Text(title)
                        .font(ThingsTheme.headingFont())
                        .foregroundStyle(ThingsTheme.primaryText)
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 24)
            Rectangle().fill(ThingsTheme.hairline).frame(height: 1).padding(.bottom, 6)
        }
    }
}

// MARK: - Someday

struct SomedayContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    private var items: [TodoItem] {
        store.somedayTodos(tagFilter: windowState.selectedTagFilterIds)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SmartListIcon(.someday, size: 22)
                    ListTitleHeader(title: "Someday")
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 18)

                let sProjects = store.somedayProjects()
                if !sProjects.isEmpty {
                    ForEach(sProjects) { project in
                        Button {
                            windowState.navigate(to: .project(project.id))
                        } label: {
                            HStack(spacing: 8) {
                                ProgressPieView(progress: store.projectProgress(projectId: project.id), size: 14, color: ThingsTheme.somedayOlive)
                                Text(project.title)
                                    .font(ThingsTheme.todoTitleFont())
                                    .foregroundStyle(ThingsTheme.primaryText)
                                Spacer()
                            }
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer().frame(height: 14)
                }

                VStack(spacing: 1) {
                    ForEach(items) { todo in
                        TodoRowContainer(
                            todo: todo,
                            orderedIds: items.map(\.id),
                            showParentSubtitle: true,
                            showScheduleIndicator: false
                        )
                    }
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }
}

// MARK: - Area

struct AreaContentView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    let area: Area

    @State private var isEditingTitle = false
    @State private var titleDraft = ""
    @FocusState private var titleFocused: Bool

    private var areaProjects: [Project] { store.projects(in: area.id) }
    private var looseTodos: [TodoItem] { store.standaloneTodos(inArea: area.id, tagFilter: windowState.selectedTagFilterIds) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    AreaCubeIcon(size: 22, color: ThingsTheme.secondaryText)
                    if isEditingTitle {
                        TextField("Area Name", text: $titleDraft)
                            .textFieldStyle(.plain)
                            .font(ThingsTheme.viewTitleFont())
                            .focused($titleFocused)
                            .onSubmit {
                                store.updateArea(area.id) { $0.title = titleDraft.isEmpty ? "Area" : titleDraft }
                                isEditingTitle = false
                            }
                    } else {
                        ListTitleHeader(title: area.title) {
                            titleDraft = area.title
                            isEditingTitle = true
                            titleFocused = true
                        }
                    }

                    Menu {
                        Button("New Project") {
                            let proj = store.createProject(title: "New Project", areaId: area.id)
                            windowState.navigate(to: .project(proj.id))
                        }
                        Button("Rename Area") {
                            titleDraft = area.title
                            isEditingTitle = true
                            titleFocused = true
                        }
                        Divider()
                        Button("Delete Area", role: .destructive) {
                            store.deleteArea(area.id)
                            windowState.navigate(to: .smartList(.today))
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 18)

                if !areaProjects.isEmpty {
                    VStack(spacing: 2) {
                        ForEach(areaProjects) { project in
                            Button {
                                windowState.navigate(to: .project(project.id))
                            } label: {
                                HStack(spacing: 9) {
                                    ProgressPieView(progress: store.projectProgress(projectId: project.id), size: 15, color: ThingsTheme.thingsBlue)
                                    Text(project.title)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(ThingsTheme.primaryText)
                                    Spacer()
                                }
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Rectangle().fill(ThingsTheme.hairline).frame(height: 1).padding(.vertical, 14)
                }

                VStack(spacing: 1) {
                    ForEach(looseTodos) { todo in
                        TodoRowContainer(
                            todo: todo,
                            orderedIds: looseTodos.map(\.id),
                            showParentSubtitle: false,
                            showScheduleIndicator: true
                        )
                    }
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }
}

// MARK: - Logbook

struct LogbookContentView: View {
    @Environment(ThingsStore.self) private var store

    private var logged: [TodoItem] { store.logbookTodos() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SmartListIcon(.logbook, size: 22)
                    ListTitleHeader(title: "Logbook")
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 18)

                if logged.isEmpty {
                    emptyHint(icon: .logbook, message: "Completed to-dos appear here.")
                } else {
                    VStack(spacing: 1) {
                        ForEach(logged) { todo in
                            TodoRowContainer(
                                todo: todo,
                                orderedIds: logged.map(\.id),
                                showParentSubtitle: true,
                                showScheduleIndicator: false,
                                showCompletionDate: true
                            )
                        }
                    }
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }
}

// MARK: - Tag Filter View

struct TagContentView: View {
    @Environment(ThingsStore.self) private var store
    let tag: Tag

    private var items: [TodoItem] { store.todos(withTag: tag.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "tag.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(ThingsTheme.thingsBlue)
                    ListTitleHeader(title: tag.name)
                    Spacer()
                }
                .padding(.top, 12)
                .padding(.bottom, 18)

                VStack(spacing: 1) {
                    ForEach(items) { todo in
                        TodoRowContainer(
                            todo: todo,
                            orderedIds: items.map(\.id),
                            showParentSubtitle: true,
                            showScheduleIndicator: true
                        )
                    }
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }
}

// MARK: - Trash

struct TrashContentView: View {
    @Environment(ThingsStore.self) private var store

    private var trashed: [TodoItem] { store.trashedTodos() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SmartListIcon(.trash, size: 21)
                    ListTitleHeader(title: "Trash")
                    Spacer()
                    if !trashed.isEmpty || !store.trashedProjects().isEmpty {
                        Button("Empty Trash") {
                            store.emptyTrash()
                        }
                        .font(.system(size: 12.5))
                        .foregroundStyle(ThingsTheme.upcomingPink)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 18)

                ForEach(trashed) { todo in
                    HStack(spacing: 8) {
                        ThingsCheckbox(status: todo.status, size: 13.5) {
                            store.restoreTodoFromTrash(todo.id)
                        }
                        Text(todo.title.isEmpty ? "Untitled" : todo.title)
                            .font(ThingsTheme.todoTitleFont())
                            .foregroundStyle(ThingsTheme.secondaryText)
                        Spacer()
                        Button("Put Back") {
                            store.restoreTodoFromTrash(todo.id)
                        }
                        .font(.system(size: 11.5))
                        .buttonStyle(.plain)
                        .foregroundStyle(ThingsTheme.thingsBlue)
                    }
                    .padding(.vertical, 5)
                }

                Spacer().frame(height: 60)
            }
            .padding(.horizontal, 44)
            .frame(maxWidth: 820, alignment: .leading)
        }
        .background(ThingsTheme.canvasBackground)
    }
}

private func emptyHint(icon: SmartList, message: String) -> some View {
    VStack(spacing: 12) {
        SmartListIcon(icon, size: 42)
            .opacity(0.28)
        Text(message)
            .font(.system(size: 14))
            .foregroundStyle(ThingsTheme.tertiaryText)
    }
    .frame(maxWidth: .infinity)
    .padding(.top, 80)
}
