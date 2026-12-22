import Foundation
import CoreGraphics
import Observation

@Observable
@MainActor
public final class WindowState {
    public var selection: NavigationSelection
    public var selectedTodoIds: Set<UUID> = []
    public var lastSelectedTodoId: UUID?
    public var expandedTodoId: UUID?
    public var selectedTagFilterIds: Set<UUID> = []
    public var isSlimMode: Bool = false
    public var sidebarWidth: CGFloat = 224
    public var showQuickFind: Bool = false
    public var quickFindInitialQuery: String = ""
    public var showLoggedInProject: Bool = false
    public var showWhenPopoverForSelection: Bool = false
    public var showMovePopoverForSelection: Bool = false
    public var showDeadlinePopoverForSelection: Bool = false
    public var showTagsPopoverForSelection: Bool = false
    public var showListSwitcherPopover: Bool = false
    public var focusTitleOfTodoId: UUID?
    public var focusTitleOfHeadingId: UUID?

    public init(initialSelection: NavigationSelection) {
        self.selection = initialSelection
    }

    public func navigate(to newSelection: NavigationSelection) {
        selection = newSelection
        selectedTodoIds = []
        lastSelectedTodoId = nil
        expandedTodoId = nil
        selectedTagFilterIds = []
        showLoggedInProject = false
    }

    public func toggleSelection(_ todoId: UUID, extend: Bool, orderedIds: [UUID]) {
        if extend {
            if selectedTodoIds.contains(todoId) {
                selectedTodoIds.remove(todoId)
            } else {
                selectedTodoIds.insert(todoId)
            }
            lastSelectedTodoId = todoId
        } else {
            selectedTodoIds = [todoId]
            lastSelectedTodoId = todoId
        }
    }

    public func selectRange(to todoId: UUID, orderedIds: [UUID]) {
        guard let anchor = lastSelectedTodoId,
              let startIdx = orderedIds.firstIndex(of: anchor),
              let endIdx = orderedIds.firstIndex(of: todoId) else {
            selectedTodoIds = [todoId]
            lastSelectedTodoId = todoId
            return
        }
        let low = min(startIdx, endIdx)
        let high = max(startIdx, endIdx)
        selectedTodoIds = Set(orderedIds[low...high])
        lastSelectedTodoId = todoId
    }

    public func openQuickFind(initialQuery: String = "") {
        quickFindInitialQuery = initialQuery
        showQuickFind = true
    }
}

@Observable
@MainActor
public final class ThingsStore {
    public var areas: [Area] = []
    public var projects: [Project] = []
    public var headings: [Heading] = []
    public var tags: [Tag] = []
    public var todos: [TodoItem] = []
    public var settings: AppSettings = AppSettings()
    public var calendarEvents: [CalendarEventItem] = []

    public private(set) var undoStack: [DatabaseSnapshot] = []
    public private(set) var redoStack: [DatabaseSnapshot] = []
    private let maxUndoCount = 50

    public let persistence: PersistenceService
    public let calendarService: CalendarService
    public let reminderService: ReminderService

    private var saveTask: Task<Void, Never>?
    private let referenceDateProvider: () -> Date

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public init(
        persistence: PersistenceService = PersistenceService(),
        calendarService: CalendarService? = nil,
        reminderService: ReminderService = ReminderService(),
        referenceDateProvider: @escaping () -> Date = { Date() },
        loadSampleIfEmpty: Bool = true
    ) {
        self.persistence = persistence
        self.calendarService = calendarService ?? CalendarService()
        self.reminderService = reminderService
        self.referenceDateProvider = referenceDateProvider

        if let snapshot = persistence.load() {
            apply(snapshot: snapshot)
        } else if loadSampleIfEmpty {
            let sample = SampleData.makeSnapshot(referenceDate: referenceDateProvider())
            apply(snapshot: sample)
            saveNow()
        }
        refreshCalendarEvents()
    }

    public var now: Date { referenceDateProvider() }

    public var initialDefaultSelection: NavigationSelection {
        if projects.contains(where: { $0.id == SampleData.preparePresentationId && !$0.isTrashed && $0.status == .open }) {
            return .project(SampleData.preparePresentationId)
        }
        return .smartList(.today)
    }

    // MARK: - Snapshot & Undo/Redo

    public func currentSnapshot() -> DatabaseSnapshot {
        DatabaseSnapshot(
            areas: areas,
            projects: projects,
            headings: headings,
            tags: tags,
            todos: todos,
            settings: settings
        )
    }

    public func apply(snapshot: DatabaseSnapshot) {
        areas = snapshot.areas
        projects = snapshot.projects
        headings = snapshot.headings
        tags = snapshot.tags
        todos = snapshot.todos
        settings = snapshot.settings
    }

    private func recordUndo() {
        undoStack.append(currentSnapshot())
        if undoStack.count > maxUndoCount {
            undoStack.removeFirst(undoStack.count - maxUndoCount)
        }
        redoStack.removeAll()
    }

    public func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(currentSnapshot())
        apply(snapshot: previous)
        scheduleSave()
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(currentSnapshot())
        apply(snapshot: next)
        scheduleSave()
    }

    public func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled, let self else { return }
            self.saveNow()
        }
    }

    public func saveNow() {
        saveTask?.cancel()
        try? persistence.save(currentSnapshot())
    }

    public func restoreSampleData() {
        recordUndo()
        let sample = SampleData.makeSnapshot(referenceDate: now)
        apply(snapshot: sample)
        refreshCalendarEvents()
        saveNow()
    }

    public func clearAllData() {
        recordUndo()
        areas = []
        projects = []
        headings = []
        tags = []
        todos = []
        settings.hasInitializedSampleData = true
        settings.useSampleCalendarEvents = false
        refreshCalendarEvents()
        saveNow()
    }

    public func exportJSON() throws -> Data {
        try persistence.exportData(currentSnapshot())
    }

    public func importJSON(_ data: Data) throws {
        let snapshot = try persistence.importData(data)
        recordUndo()
        apply(snapshot: snapshot)
        refreshCalendarEvents()
        saveNow()
    }

    public func refreshCalendarEvents() {
        guard settings.showCalendarEvents else {
            calendarEvents = []
            return
        }
        calendarEvents = calendarService.events(
            from: now,
            days: 14,
            enabledCalendarIds: settings.enabledCalendarIdentifiers,
            useSampleFallback: settings.useSampleCalendarEvents
        )
    }

    // MARK: - Counts & Lookups

    public var inboxCount: Int {
        inboxTodos().count
    }

    public var todayCount: Int {
        todayDaytimeTodos().count + todayEveningTodos().count
    }

    public var todayDeadlineCount: Int {
        let todayIds = Set((todayDaytimeTodos() + todayEveningTodos()).map(\.id))
        return todos.filter { todo in
            todo.isOpen && todo.isDeadlineDueTodayOrOverdue(referenceDate: now) && (todayIds.contains(todo.id) || todo.schedule.isDueTodayOrEarlier(referenceDate: now) || todo.schedule.isEvening || todo.schedule.isAnytime || todo.schedule.isInbox)
        }.count
    }

    public var trashCount: Int {
        todos.filter(\.isTrashed).count + projects.filter(\.isTrashed).count
    }

    public func area(by id: UUID?) -> Area? {
        guard let id else { return nil }
        return areas.first(where: { $0.id == id })
    }

    public func project(by id: UUID?) -> Project? {
        guard let id else { return nil }
        return projects.first(where: { $0.id == id })
    }

    public func heading(by id: UUID?) -> Heading? {
        guard let id else { return nil }
        return headings.first(where: { $0.id == id })
    }

    public func tag(by id: UUID) -> Tag? {
        tags.first(where: { $0.id == id })
    }

    public func todo(by id: UUID) -> TodoItem? {
        todos.first(where: { $0.id == id })
    }

    public func sortedAreas() -> [Area] {
        areas.sorted { $0.sortOrder < $1.sortOrder }
    }

    public func projects(in areaId: UUID?, includeSomeday: Bool = true, includeCompleted: Bool = false) -> [Project] {
        projects.filter { project in
            guard !project.isTrashed else { return false }
            if project.areaId != areaId { return false }
            if !includeCompleted && project.status != .open { return false }
            if !includeSomeday && project.schedule.isSomeday { return false }
            return true
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func standaloneProjects(includeCompleted: Bool = false) -> [Project] {
        projects(in: nil, includeCompleted: includeCompleted)
    }

    public func headings(in projectId: UUID, includeArchived: Bool = false) -> [Heading] {
        headings.filter { h in
            h.projectId == projectId && (includeArchived || !h.isArchived)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func projectProgress(projectId: UUID) -> Double {
        let projectTodos = todos.filter { $0.projectId == projectId && !$0.isTrashed }
        guard !projectTodos.isEmpty else { return 0 }
        let finished = projectTodos.filter { $0.status != .open }.count
        return Double(finished) / Double(projectTodos.count)
    }

    public func parentSubtitle(for todo: TodoItem) -> String? {
        if let projectId = todo.projectId, let project = project(by: projectId) {
            return project.title
        }
        if let areaId = todo.areaId, let area = area(by: areaId) {
            return area.title
        }
        return nil
    }

    // MARK: - Smart List Queries

    public func inboxTodos() -> [TodoItem] {
        todos.filter { $0.isOpen && $0.schedule.isInbox && $0.projectId == nil && $0.areaId == nil }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func todayDaytimeTodos(tagFilter: Set<UUID> = []) -> [TodoItem] {
        let ref = now
        return todos.filter { todo in
            guard todo.isOpen else { return false }
            if let projectId = todo.projectId, let proj = project(by: projectId), proj.isTrashed || proj.status != .open || proj.schedule.isSomeday {
                return false
            }
            let inToday = todo.schedule.isDueTodayOrEarlier(referenceDate: ref)
            guard inToday else { return false }
            return matchesTagFilter(todo, filter: tagFilter)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func todayEveningTodos(tagFilter: Set<UUID> = []) -> [TodoItem] {
        todos.filter { todo in
            guard todo.isOpen, todo.schedule.isEvening else { return false }
            if let projectId = todo.projectId, let proj = project(by: projectId), proj.isTrashed || proj.status != .open || proj.schedule.isSomeday {
                return false
            }
            return matchesTagFilter(todo, filter: tagFilter)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func anytimeTodos(tagFilter: Set<UUID> = []) -> [TodoItem] {
        let ref = now
        return todos.filter { todo in
            guard todo.isOpen else { return false }
            if todo.schedule.isInbox || todo.schedule.isSomeday { return false }
            if todo.schedule.isFutureDate(referenceDate: ref) { return false }
            if let projectId = todo.projectId, let proj = project(by: projectId), proj.isTrashed || proj.status != .open || proj.schedule.isSomeday {
                return false
            }
            return matchesTagFilter(todo, filter: tagFilter)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func somedayTodos(tagFilter: Set<UUID> = []) -> [TodoItem] {
        todos.filter { todo in
            guard todo.isOpen else { return false }
            let projectIsSomeday = todo.projectId.flatMap { project(by: $0)?.schedule.isSomeday } ?? false
            guard todo.schedule.isSomeday || projectIsSomeday else { return false }
            return matchesTagFilter(todo, filter: tagFilter)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func somedayProjects() -> [Project] {
        projects.filter { !$0.isTrashed && $0.status == .open && $0.schedule.isSomeday }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func logbookTodos() -> [TodoItem] {
        todos.filter { $0.isCompletedOrCanceled && $0.isLogged }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
    }

    public func unloggedCompletedTodos() -> [TodoItem] {
        todos.filter { $0.isCompletedOrCanceled && !$0.isLogged }
    }

    public func trashedTodos() -> [TodoItem] {
        todos.filter(\.isTrashed)
            .sorted { ($0.trashedAt ?? $0.createdAt) > ($1.trashedAt ?? $1.createdAt) }
    }

    public func trashedProjects() -> [Project] {
        projects.filter(\.isTrashed)
    }

    public func todos(inProject projectId: UUID, headingId: UUID? = nil, includeLogged: Bool = false, tagFilter: Set<UUID> = []) -> [TodoItem] {
        todos.filter { todo in
            guard !todo.isTrashed else { return false }
            guard todo.projectId == projectId else { return false }
            guard todo.headingId == headingId else { return false }
            if !includeLogged && todo.isLogged { return false }
            return matchesTagFilter(todo, filter: tagFilter)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func loggedTodos(inProject projectId: UUID) -> [TodoItem] {
        todos.filter { !$0.isTrashed && $0.projectId == projectId && $0.isLogged }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
    }

    public func standaloneTodos(inArea areaId: UUID, tagFilter: Set<UUID> = []) -> [TodoItem] {
        todos.filter { todo in
            guard todo.isOpen, todo.projectId == nil, todo.areaId == areaId else { return false }
            return matchesTagFilter(todo, filter: tagFilter)
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func todos(withTag tagId: UUID) -> [TodoItem] {
        todos.filter { todo in
            guard todo.isOpen else { return false }
            if todo.tagIds.contains(tagId) { return true }
            if let projectId = todo.projectId, let proj = project(by: projectId), proj.tagIds.contains(tagId) {
                return true
            }
            if let areaId = todo.areaId, let area = area(by: areaId), area.tagIds.contains(tagId) {
                return true
            }
            return false
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func availableTags(forTodos items: [TodoItem], extraTagIds: [UUID] = []) -> [Tag] {
        var ids = Set(extraTagIds)
        for item in items {
            ids.formUnion(item.tagIds)
        }
        return tags.filter { ids.contains($0.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func upcomingTodos(on day: Date, calendar: Calendar = .current) -> [TodoItem] {
        let dayStart = calendar.startOfDay(for: day)
        return todos.filter { todo in
            guard todo.isOpen else { return false }
            if let scheduled = todo.schedule.scheduledDate,
               calendar.isDate(scheduled, inSameDayAs: dayStart) {
                return true
            }
            return false
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    public func deadlines(on day: Date, calendar: Calendar = .current) -> [TodoItem] {
        let dayStart = calendar.startOfDay(for: day)
        return todos.filter { todo in
            guard todo.isOpen, let deadline = todo.deadline else { return false }
            if !calendar.isDate(deadline, inSameDayAs: dayStart) { return false }
            if let scheduled = todo.schedule.scheduledDate, calendar.isDate(scheduled, inSameDayAs: dayStart) {
                return false // Avoid duplicating item already shown in that day's list
            }
            return true
        }
    }

    public func virtualUpcomingOccurrences(horizonDays: Int = 60) -> [VirtualUpcomingItem] {
        RecurrenceEngine.virtualUpcomingOccurrences(for: todos, horizonDays: horizonDays, referenceDate: now)
    }

    public func calendarEvents(on day: Date, calendar: Calendar = .current) -> [CalendarEventItem] {
        calendarEvents.filter { calendar.isDate($0.startDate, inSameDayAs: day) }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay && !rhs.isAllDay }
                return lhs.startDate < rhs.startDate
            }
    }

    public func matchesTagFilter(_ todo: TodoItem, filter: Set<UUID>) -> Bool {
        if filter.isEmpty { return true }
        return !filter.isDisjoint(with: todo.tagIds)
    }

    // MARK: - To-Do Mutations

    @discardableResult
    public func createTodo(
        title: String = "",
        notes: String = "",
        schedule: ScheduleKind = .inbox,
        projectId: UUID? = nil,
        areaId: UUID? = nil,
        headingId: UUID? = nil,
        deadline: Date? = nil,
        tagIds: [UUID] = [],
        reminderTime: Date? = nil,
        atIndex: Int? = nil
    ) -> TodoItem {
        recordUndo()
        let siblings = todos.filter { $0.projectId == projectId && $0.headingId == headingId && !$0.isTrashed }
        let sortOrder = atIndex ?? ((siblings.map(\.sortOrder).max() ?? -1) + 1)

        if let atIndex {
            for idx in todos.indices where todos[idx].projectId == projectId && todos[idx].headingId == headingId && !todos[idx].isTrashed && todos[idx].sortOrder >= atIndex {
                todos[idx].sortOrder += 1
            }
        }

        let item = TodoItem(
            title: title,
            notes: notes,
            status: .open,
            schedule: schedule,
            reminderTime: reminderTime,
            deadline: deadline,
            projectId: projectId,
            areaId: projectId == nil ? areaId : nil,
            headingId: projectId != nil ? headingId : nil,
            tagIds: tagIds,
            sortOrder: sortOrder,
            createdAt: now
        )
        todos.append(item)
        reminderService.scheduleReminder(for: item)
        scheduleSave()
        return item
    }

    @discardableResult
    public func createTodoForSelection(_ selection: NavigationSelection, atIndex: Int? = nil) -> TodoItem {
        switch selection {
        case .smartList(.inbox):
            return createTodo(schedule: .inbox, atIndex: atIndex)
        case .smartList(.today):
            return createTodo(schedule: .today, atIndex: atIndex)
        case .smartList(.upcoming):
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) ?? now
            return createTodo(schedule: .date(tomorrow), atIndex: atIndex)
        case .smartList(.anytime):
            return createTodo(schedule: .anytime, atIndex: atIndex)
        case .smartList(.someday):
            return createTodo(schedule: .someday, atIndex: atIndex)
        case .smartList(.logbook), .smartList(.trash):
            return createTodo(schedule: .inbox)
        case .area(let areaId):
            return createTodo(schedule: .anytime, areaId: areaId, atIndex: atIndex)
        case .project(let projectId):
            return createTodo(schedule: .anytime, projectId: projectId, atIndex: atIndex)
        case .tag(let tagId):
            return createTodo(schedule: .anytime, tagIds: [tagId], atIndex: atIndex)
        }
    }

    public func updateTodo(_ id: UUID, mutate: (inout TodoItem) -> Void) {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        mutate(&todos[index])
        reminderService.scheduleReminder(for: todos[index])
        scheduleSave()
    }

    public func setTodoStatus(_ id: UUID, status: ItemStatus) {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        let wasOpen = todos[index].status == .open
        todos[index].status = status

        if status != .open {
            todos[index].completedAt = now
            reminderService.cancelReminder(for: id)

            // Handle repeating to-do completion
            if wasOpen, let rule = todos[index].repeatRule {
                let completedCopy = TodoItem(
                    title: todos[index].title,
                    notes: todos[index].notes,
                    status: status,
                    schedule: todos[index].schedule,
                    deadline: todos[index].deadline,
                    projectId: todos[index].projectId,
                    areaId: todos[index].areaId,
                    headingId: todos[index].headingId,
                    tagIds: todos[index].tagIds,
                    checklist: todos[index].checklist,
                    repeatRule: nil,
                    sortOrder: todos[index].sortOrder,
                    createdAt: todos[index].createdAt,
                    completedAt: now,
                    isLogged: true
                )
                todos.append(completedCopy)

                let base = rule.mode == .afterCompletion
                    ? Calendar.current.startOfDay(for: now)
                    : RecurrenceEngine.baseDate(for: todos[index], referenceDate: now)
                if let next = RecurrenceEngine.nextDate(from: base, rule: rule) {
                    todos[index].status = .open
                    todos[index].completedAt = nil
                    todos[index].isLogged = false
                    todos[index].schedule = .date(next)
                    for ci in todos[index].checklist.indices {
                        todos[index].checklist[ci].isCompleted = false
                    }
                    reminderService.scheduleReminder(for: todos[index])
                } else {
                    todos[index].isLogged = (settings.logCompletedTiming == .immediately)
                }
            } else {
                todos[index].isLogged = (settings.logCompletedTiming == .immediately)
            }
        } else {
            todos[index].completedAt = nil
            todos[index].isLogged = false
            reminderService.scheduleReminder(for: todos[index])
        }

        scheduleSave()
    }

    public func toggleComplete(_ id: UUID) {
        guard let item = todo(by: id) else { return }
        setTodoStatus(id, status: item.status == .open ? .completed : .open)
    }

    public func logCompletedItems() {
        recordUndo()
        for idx in todos.indices where todos[idx].isCompletedOrCanceled && !todos[idx].isLogged {
            todos[idx].isLogged = true
        }
        scheduleSave()
    }

    public func batchComplete(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        for id in ids {
            setTodoStatus(id, status: .completed)
        }
    }

    public func batchCancel(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        for id in ids {
            setTodoStatus(id, status: .canceled)
        }
    }

    public func batchSchedule(_ ids: Set<UUID>, schedule: ScheduleKind, reminderTime: Date? = nil, updateReminder: Bool = false) {
        guard !ids.isEmpty else { return }
        recordUndo()
        for idx in todos.indices where ids.contains(todos[idx].id) {
            todos[idx].schedule = schedule
            if updateReminder {
                todos[idx].reminderTime = reminderTime
            }
            reminderService.scheduleReminder(for: todos[idx])
        }
        scheduleSave()
    }

    public func batchSetDeadline(_ ids: Set<UUID>, deadline: Date?) {
        guard !ids.isEmpty else { return }
        recordUndo()
        for idx in todos.indices where ids.contains(todos[idx].id) {
            todos[idx].deadline = deadline
        }
        scheduleSave()
    }

    public func batchToggleTag(_ ids: Set<UUID>, tagId: UUID) {
        guard !ids.isEmpty else { return }
        recordUndo()
        let selected = todos.filter { ids.contains($0.id) }
        let allHaveTag = selected.allSatisfy { $0.tagIds.contains(tagId) }
        for idx in todos.indices where ids.contains(todos[idx].id) {
            if allHaveTag {
                todos[idx].tagIds.removeAll { $0 == tagId }
            } else if !todos[idx].tagIds.contains(tagId) {
                todos[idx].tagIds.append(tagId)
            }
        }
        scheduleSave()
    }

    public func batchMove(_ ids: Set<UUID>, to destination: MoveDestination) {
        guard !ids.isEmpty else { return }
        recordUndo()
        for idx in todos.indices where ids.contains(todos[idx].id) {
            switch destination {
            case .inbox:
                todos[idx].projectId = nil
                todos[idx].areaId = nil
                todos[idx].headingId = nil
                todos[idx].schedule = .inbox
            case .area(let areaId):
                todos[idx].projectId = nil
                todos[idx].areaId = areaId
                todos[idx].headingId = nil
                if todos[idx].schedule.isInbox { todos[idx].schedule = .anytime }
            case .project(let projectId):
                todos[idx].projectId = projectId
                todos[idx].areaId = nil
                todos[idx].headingId = nil
                if todos[idx].schedule.isInbox { todos[idx].schedule = .anytime }
            case .heading(let projectId, let headingId):
                todos[idx].projectId = projectId
                todos[idx].areaId = nil
                todos[idx].headingId = headingId
                if todos[idx].schedule.isInbox { todos[idx].schedule = .anytime }
            }
        }
        scheduleSave()
    }

    public func duplicateTodos(_ ids: Set<UUID>) -> [UUID] {
        guard !ids.isEmpty else { return [] }
        recordUndo()
        var newIds: [UUID] = []
        for item in todos where ids.contains(item.id) {
            var copy = item
            copy.id = UUID()
            copy.createdAt = now
            copy.sortOrder = item.sortOrder + 1
            copy.checklist = item.checklist.map { ChecklistItem(title: $0.title, isCompleted: $0.isCompleted, sortOrder: $0.sortOrder) }
            todos.append(copy)
            newIds.append(copy.id)
        }
        scheduleSave()
        return newIds
    }

    public func trashTodos(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        recordUndo()
        for idx in todos.indices where ids.contains(todos[idx].id) {
            todos[idx].isTrashed = true
            todos[idx].trashedAt = now
            reminderService.cancelReminder(for: todos[idx].id)
        }
        scheduleSave()
    }

    public func restoreTodoFromTrash(_ id: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        todos[idx].isTrashed = false
        todos[idx].trashedAt = nil
        reminderService.scheduleReminder(for: todos[idx])
        scheduleSave()
    }

    public func emptyTrash() {
        recordUndo()
        todos.removeAll(where: \.isTrashed)
        let trashedProjectIds = Set(projects.filter(\.isTrashed).map(\.id))
        projects.removeAll(where: \.isTrashed)
        headings.removeAll { trashedProjectIds.contains($0.projectId) }
        todos.removeAll { $0.projectId.map { trashedProjectIds.contains($0) } ?? false }
        scheduleSave()
    }

    public func reorderTodo(draggedId: UUID, before targetId: UUID, inHeading headingId: UUID?, inProject projectId: UUID?) {
        guard draggedId != targetId,
              let dragIdx = todos.firstIndex(where: { $0.id == draggedId }),
              todos.contains(where: { $0.id == targetId }) else { return }
        recordUndo()
        todos[dragIdx].projectId = projectId
        todos[dragIdx].headingId = headingId

        var group = todos.filter { $0.projectId == projectId && $0.headingId == headingId && !$0.isTrashed && $0.id != draggedId }
            .sorted { $0.sortOrder < $1.sortOrder }
        let insertIndex = group.firstIndex(where: { $0.id == targetId }) ?? group.endIndex
        group.insert(todos[dragIdx], at: insertIndex)
        for (offset, item) in group.enumerated() {
            if let idx = todos.firstIndex(where: { $0.id == item.id }) {
                todos[idx].sortOrder = offset
            }
        }
        scheduleSave()
    }

    public func moveTodoToHeading(todoId: UUID, headingId: UUID?, projectId: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == todoId }) else { return }
        recordUndo()
        let maxOrder = todos.filter { $0.projectId == projectId && $0.headingId == headingId && !$0.isTrashed }
            .map(\.sortOrder).max() ?? -1
        todos[idx].projectId = projectId
        todos[idx].areaId = nil
        todos[idx].headingId = headingId
        todos[idx].sortOrder = maxOrder + 1
        if todos[idx].schedule.isInbox {
            todos[idx].schedule = .anytime
        }
        scheduleSave()
    }

    public func dropTodo(_ todoId: UUID, onto smartList: SmartList) {
        switch smartList {
        case .inbox:
            batchMove([todoId], to: .inbox)
        case .today:
            batchSchedule([todoId], schedule: .today)
        case .upcoming:
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) ?? now
            batchSchedule([todoId], schedule: .date(tomorrow))
        case .anytime:
            batchSchedule([todoId], schedule: .anytime)
        case .someday:
            batchSchedule([todoId], schedule: .someday)
        case .logbook:
            setTodoStatus(todoId, status: .completed)
            updateTodo(todoId) { $0.isLogged = true }
        case .trash:
            trashTodos([todoId])
        }
    }

    // MARK: - Checklist Helpers

    public func addChecklistItem(to todoId: UUID, title: String = "") {
        guard let idx = todos.firstIndex(where: { $0.id == todoId }) else { return }
        recordUndo()
        let nextOrder = (todos[idx].checklist.map(\.sortOrder).max() ?? -1) + 1
        todos[idx].checklist.append(ChecklistItem(title: title, sortOrder: nextOrder))
        scheduleSave()
    }

    public func toggleChecklistItem(todoId: UUID, itemId: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == todoId }),
              let cIdx = todos[idx].checklist.firstIndex(where: { $0.id == itemId }) else { return }
        recordUndo()
        todos[idx].checklist[cIdx].isCompleted.toggle()
        scheduleSave()
    }

    public func updateChecklistItem(todoId: UUID, itemId: UUID, title: String) {
        guard let idx = todos.firstIndex(where: { $0.id == todoId }),
              let cIdx = todos[idx].checklist.firstIndex(where: { $0.id == itemId }) else { return }
        todos[idx].checklist[cIdx].title = title
        scheduleSave()
    }

    public func deleteChecklistItem(todoId: UUID, itemId: UUID) {
        guard let idx = todos.firstIndex(where: { $0.id == todoId }) else { return }
        recordUndo()
        todos[idx].checklist.removeAll { $0.id == itemId }
        scheduleSave()
    }

    public func appendChecklistFromPastedText(_ text: String, to todoId: UUID) {
        let lines = text
            .components(separatedBy: .newlines)
            .map { line -> String in
                var s = line.trimmingCharacters(in: .whitespaces)
                // Strip markdown / bullet prefixes: "- ", "* ", "• ", "1. ", "[ ] "
                s = s.replacingOccurrences(of: "^(?:[-*•]|\\d+[.)]|\\[[ xX]?\\])\\s+", with: "", options: .regularExpression)
                return s.trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty, let idx = todos.firstIndex(where: { $0.id == todoId }) else { return }
        recordUndo()
        var nextOrder = (todos[idx].checklist.map(\.sortOrder).max() ?? -1) + 1
        for line in lines {
            todos[idx].checklist.append(ChecklistItem(title: line, sortOrder: nextOrder))
            nextOrder += 1
        }
        scheduleSave()
    }

    // MARK: - Area, Project, Heading, Tag Mutations

    @discardableResult
    public func createArea(title: String = "New Area") -> Area {
        recordUndo()
        let nextOrder = (areas.map(\.sortOrder).max() ?? -1) + 1
        let area = Area(title: title, sortOrder: nextOrder)
        areas.append(area)
        scheduleSave()
        return area
    }

    public func updateArea(_ id: UUID, mutate: (inout Area) -> Void) {
        guard let idx = areas.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        mutate(&areas[idx])
        scheduleSave()
    }

    public func deleteArea(_ id: UUID) {
        recordUndo()
        for idx in projects.indices where projects[idx].areaId == id {
            projects[idx].areaId = nil
        }
        for idx in todos.indices where todos[idx].areaId == id {
            todos[idx].areaId = nil
        }
        areas.removeAll { $0.id == id }
        scheduleSave()
    }

    @discardableResult
    public func createProject(title: String = "New Project", areaId: UUID? = nil, schedule: ScheduleKind = .anytime) -> Project {
        recordUndo()
        let siblings = projects.filter { $0.areaId == areaId && !$0.isTrashed }
        let nextOrder = (siblings.map(\.sortOrder).max() ?? -1) + 1
        let project = Project(title: title, areaId: areaId, schedule: schedule, sortOrder: nextOrder)
        projects.append(project)
        scheduleSave()
        return project
    }

    public func updateProject(_ id: UUID, mutate: (inout Project) -> Void) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        mutate(&projects[idx])
        scheduleSave()
    }

    public func trashProject(_ id: UUID) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        projects[idx].isTrashed = true
        for tIdx in todos.indices where todos[tIdx].projectId == id {
            todos[tIdx].isTrashed = true
            todos[tIdx].trashedAt = now
            reminderService.cancelReminder(for: todos[tIdx].id)
        }
        scheduleSave()
    }

    public func completeProject(_ id: UUID) {
        guard let idx = projects.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        projects[idx].status = .completed
        projects[idx].completedAt = now
        for tIdx in todos.indices where todos[tIdx].projectId == id && todos[tIdx].status == .open {
            todos[tIdx].status = .completed
            todos[tIdx].completedAt = now
            todos[tIdx].isLogged = true
        }
        scheduleSave()
    }

    @discardableResult
    public func createHeading(in projectId: UUID, title: String = "New Heading") -> Heading {
        recordUndo()
        let siblings = headings.filter { $0.projectId == projectId && !$0.isArchived }
        let nextOrder = (siblings.map(\.sortOrder).max() ?? -1) + 1
        let heading = Heading(projectId: projectId, title: title, sortOrder: nextOrder)
        headings.append(heading)
        scheduleSave()
        return heading
    }

    public func updateHeading(_ id: UUID, title: String) {
        guard let idx = headings.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        headings[idx].title = title
        scheduleSave()
    }

    public func archiveHeading(_ id: UUID) {
        guard let idx = headings.firstIndex(where: { $0.id == id }) else { return }
        recordUndo()
        headings[idx].isArchived = true
        for tIdx in todos.indices where todos[tIdx].headingId == id && todos[tIdx].status != .open {
            todos[tIdx].isLogged = true
        }
        scheduleSave()
    }

    public func deleteHeading(_ id: UUID, deleteTasks: Bool = false) {
        recordUndo()
        if deleteTasks {
            for tIdx in todos.indices where todos[tIdx].headingId == id {
                todos[tIdx].isTrashed = true
                todos[tIdx].trashedAt = now
            }
        } else {
            for tIdx in todos.indices where todos[tIdx].headingId == id {
                todos[tIdx].headingId = nil
            }
        }
        headings.removeAll { $0.id == id }
        scheduleSave()
    }

    public func reorderHeading(draggedId: UUID, before targetId: UUID, in projectId: UUID) {
        guard draggedId != targetId else { return }
        recordUndo()
        var list = headings(in: projectId)
        guard let fromIdx = list.firstIndex(where: { $0.id == draggedId }),
              let toIdx = list.firstIndex(where: { $0.id == targetId }) else { return }
        let moved = list.remove(at: fromIdx)
        list.insert(moved, at: toIdx)
        for (offset, item) in list.enumerated() {
            if let idx = headings.firstIndex(where: { $0.id == item.id }) {
                headings[idx].sortOrder = offset
            }
        }
        scheduleSave()
    }

    @discardableResult
    public func createOrFindTag(named rawName: String) -> Tag {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = tags.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            return existing
        }
        recordUndo()
        let tag = Tag(name: name.isEmpty ? "Tag" : name)
        tags.append(tag)
        scheduleSave()
        return tag
    }

    public func deleteTag(_ id: UUID) {
        recordUndo()
        tags.removeAll { $0.id == id }
        for idx in todos.indices { todos[idx].tagIds.removeAll { $0 == id } }
        for idx in projects.indices { projects[idx].tagIds.removeAll { $0 == id } }
        for idx in areas.indices { areas[idx].tagIds.removeAll { $0 == id } }
        scheduleSave()
    }

    // MARK: - Quick Find Fuzzy Search

    public func search(query: String) -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var results: [SearchResult] = []

        if q.isEmpty {
            for list in SmartList.allCases where list != .trash {
                results.append(SearchResult(id: "sl-\(list.rawValue)", title: list.title, subtitle: "List", kind: .smartList(list), score: 100))
            }
            for project in projects.filter({ !$0.isTrashed && $0.status == .open }).prefix(6) {
                let sub = area(by: project.areaId)?.title ?? "Project"
                results.append(SearchResult(id: "pr-\(project.id)", title: project.title, subtitle: sub, kind: .project(project.id), score: 80))
            }
            for tag in tags.prefix(5) {
                results.append(SearchResult(id: "tg-\(tag.id)", title: tag.name, subtitle: "Tag", kind: .tag(tag.id), score: 70))
            }
            return results
        }

        // Smart Lists
        for list in SmartList.allCases {
            if let score = fuzzyScore(query: q, target: list.title) {
                results.append(SearchResult(id: "sl-\(list.rawValue)", title: list.title, subtitle: "List", kind: .smartList(list), score: score + 25))
            }
        }

        // Tags
        for tag in tags {
            if let score = fuzzyScore(query: q, target: tag.name) {
                results.append(SearchResult(id: "tg-\(tag.id)", title: tag.name, subtitle: "Tag", kind: .tag(tag.id), score: score + 20))
            }
        }

        // Areas
        for area in sortedAreas() {
            if let score = fuzzyScore(query: q, target: area.title) {
                results.append(SearchResult(id: "ar-\(area.id)", title: area.title, subtitle: "Area", kind: .area(area.id), score: score + 18))
            }
        }

        // Projects
        for project in projects where !project.isTrashed {
            if let score = fuzzyScore(query: q, target: project.title) {
                let sub = area(by: project.areaId)?.title ?? "Project"
                results.append(SearchResult(id: "pr-\(project.id)", title: project.title, subtitle: sub, kind: .project(project.id), score: score + 15))
            }
        }

        // Headings
        for heading in headings where !heading.isArchived {
            if let score = fuzzyScore(query: q, target: heading.title),
               let proj = project(by: heading.projectId), !proj.isTrashed {
                results.append(SearchResult(id: "hd-\(heading.id)", title: heading.title, subtitle: proj.title, kind: .heading(projectId: proj.id, headingId: heading.id), score: score + 10))
            }
        }

        // To-Dos (open first, then logged)
        for todo in todos where !todo.isTrashed {
            let titleScore = fuzzyScore(query: q, target: todo.title)
            let notesScore = todo.notes.lowercased().contains(q) ? 20 : nil
            let tagMatch = todo.tagIds.compactMap { tag(by: $0)?.name }.contains { $0.lowercased().contains(q) } ? 35 : nil
            guard let best = [titleScore, notesScore, tagMatch].compactMap({ $0 }).max() else { continue }
            let sub = parentSubtitle(for: todo) ?? (todo.isLogged ? "Logbook" : todo.schedule.isInbox ? "Inbox" : "To-Do")
            let bonus = todo.isOpen ? 5 : -15
            results.append(SearchResult(id: "td-\(todo.id)", title: todo.title, subtitle: sub, kind: .todo(todoId: todo.id, projectId: todo.projectId, isLogged: todo.isLogged), score: best + bonus))
        }

        return results.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
        .prefix(30)
        .map { $0 }
    }

    private func fuzzyScore(query: String, target: String) -> Int? {
        let t = target.lowercased()
        if t == query { return 100 }
        if t.hasPrefix(query) { return 85 }
        if t.contains(query) { return 65 }

        // Subsequence match
        var qIdx = query.startIndex
        var consecutive = 0
        var maxConsecutive = 0
        for ch in t {
            if qIdx < query.endIndex && ch == query[qIdx] {
                qIdx = query.index(after: qIdx)
                consecutive += 1
                maxConsecutive = max(maxConsecutive, consecutive)
            } else {
                consecutive = 0
            }
        }
        if qIdx == query.endIndex {
            return 30 + maxConsecutive * 5
        }
        return nil
    }
}

public enum MoveDestination: Hashable {
    case inbox
    case area(UUID)
    case project(UUID)
    case heading(projectId: UUID, headingId: UUID)
}
