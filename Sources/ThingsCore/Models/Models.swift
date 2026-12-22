import Foundation

public enum SmartList: String, Codable, CaseIterable, Identifiable, Hashable {
    case inbox
    case today
    case upcoming
    case anytime
    case someday
    case logbook
    case trash

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inbox: return "Inbox"
        case .today: return "Today"
        case .upcoming: return "Upcoming"
        case .anytime: return "Anytime"
        case .someday: return "Someday"
        case .logbook: return "Logbook"
        case .trash: return "Trash"
        }
    }

    public var shortcutDigit: String? {
        switch self {
        case .inbox: return "1"
        case .today: return "2"
        case .upcoming: return "3"
        case .anytime: return "4"
        case .someday: return "5"
        case .logbook: return "6"
        case .trash: return nil
        }
    }
}

public enum NavigationSelection: Codable, Hashable {
    case smartList(SmartList)
    case area(UUID)
    case project(UUID)
    case tag(UUID)
}

public enum ScheduleKind: Codable, Hashable {
    case inbox
    case today
    case evening
    case date(Date)
    case anytime
    case someday

    public var isToday: Bool {
        switch self {
        case .today: return true
        case .date(let d): return Calendar.current.isDateInToday(d)
        default: return false
        }
    }

    public var isEvening: Bool {
        if case .evening = self { return true }
        return false
    }

    public var isSomeday: Bool {
        if case .someday = self { return true }
        return false
    }

    public var isAnytime: Bool {
        if case .anytime = self { return true }
        return false
    }

    public var isInbox: Bool {
        if case .inbox = self { return true }
        return false
    }

    public var scheduledDate: Date? {
        if case .date(let d) = self { return d }
        return nil
    }

    public func isDueTodayOrEarlier(referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        switch self {
        case .today:
            return true
        case .date(let date):
            let startOfRef = calendar.startOfDay(for: referenceDate)
            let startOfDate = calendar.startOfDay(for: date)
            return startOfDate <= startOfRef
        default:
            return false
        }
    }

    public func isFutureDate(referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard case .date(let date) = self else { return false }
        let startOfRef = calendar.startOfDay(for: referenceDate)
        let startOfDate = calendar.startOfDay(for: date)
        return startOfDate > startOfRef
    }
}

public enum ItemStatus: String, Codable, Hashable {
    case open
    case completed
    case canceled
}

public enum RepeatFrequency: String, Codable, CaseIterable, Identifiable, Hashable {
    case daily
    case weekly
    case monthly
    case yearly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .daily: return "Day"
        case .weekly: return "Week"
        case .monthly: return "Month"
        case .yearly: return "Year"
        }
    }

    public var pluralDisplayName: String {
        switch self {
        case .daily: return "Days"
        case .weekly: return "Weeks"
        case .monthly: return "Months"
        case .yearly: return "Years"
        }
    }
}

public enum RepeatMode: String, Codable, CaseIterable, Identifiable, Hashable {
    case onSchedule
    case afterCompletion

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .onSchedule: return "Regularly"
        case .afterCompletion: return "After Completion"
        }
    }
}

public struct RepeatRule: Codable, Hashable {
    public var frequency: RepeatFrequency
    public var interval: Int
    /// Calendar weekday numbers (1 = Sunday ... 7 = Saturday) for weekly repeats.
    public var weekdays: [Int]
    public var dayOfMonth: Int?
    public var mode: RepeatMode
    public var endDate: Date?

    public init(
        frequency: RepeatFrequency = .weekly,
        interval: Int = 1,
        weekdays: [Int] = [],
        dayOfMonth: Int? = nil,
        mode: RepeatMode = .onSchedule,
        endDate: Date? = nil
    ) {
        self.frequency = frequency
        self.interval = max(1, interval)
        self.weekdays = weekdays
        self.dayOfMonth = dayOfMonth
        self.mode = mode
        self.endDate = endDate
    }

    public var summary: String {
        let unit = interval == 1 ? frequency.displayName.lowercased() : "\(interval) \(frequency.pluralDisplayName.lowercased())"
        let prefix = mode == .afterCompletion ? "After completion, every \(unit)" : "Every \(unit)"
        if frequency == .weekly && !weekdays.isEmpty {
            let symbols = Calendar.current.shortWeekdaySymbols
            let names = weekdays.sorted().compactMap { idx -> String? in
                guard idx >= 1 && idx <= symbols.count else { return nil }
                return symbols[idx - 1]
            }
            if !names.isEmpty {
                return "\(prefix) on \(names.joined(separator: ", "))"
            }
        }
        return prefix
    }
}

public struct ChecklistItem: Codable, Identifiable, Hashable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
    }
}

public struct Tag: Codable, Identifiable, Hashable {
    public var id: UUID
    public var name: String
    public var parentId: UUID?
    public var shortcutKey: String?

    public init(
        id: UUID = UUID(),
        name: String,
        parentId: UUID? = nil,
        shortcutKey: String? = nil
    ) {
        self.id = id
        self.name = name
        self.parentId = parentId
        self.shortcutKey = shortcutKey
    }
}

public struct Heading: Codable, Identifiable, Hashable {
    public var id: UUID
    public var projectId: UUID
    public var title: String
    public var sortOrder: Int
    public var isArchived: Bool

    public init(
        id: UUID = UUID(),
        projectId: UUID,
        title: String,
        sortOrder: Int = 0,
        isArchived: Bool = false
    ) {
        self.id = id
        self.projectId = projectId
        self.title = title
        self.sortOrder = sortOrder
        self.isArchived = isArchived
    }
}

public struct TodoItem: Codable, Identifiable, Hashable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var status: ItemStatus
    public var schedule: ScheduleKind
    public var reminderTime: Date?
    public var deadline: Date?
    public var projectId: UUID?
    public var areaId: UUID?
    public var headingId: UUID?
    public var tagIds: [UUID]
    public var checklist: [ChecklistItem]
    public var repeatRule: RepeatRule?
    public var sortOrder: Int
    public var createdAt: Date
    public var completedAt: Date?
    public var isTrashed: Bool
    public var trashedAt: Date?
    /// If true, this item stays logged immediately or inside the project until logged.
    public var isLogged: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        status: ItemStatus = .open,
        schedule: ScheduleKind = .inbox,
        reminderTime: Date? = nil,
        deadline: Date? = nil,
        projectId: UUID? = nil,
        areaId: UUID? = nil,
        headingId: UUID? = nil,
        tagIds: [UUID] = [],
        checklist: [ChecklistItem] = [],
        repeatRule: RepeatRule? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        isTrashed: Bool = false,
        trashedAt: Date? = nil,
        isLogged: Bool = false
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.status = status
        self.schedule = schedule
        self.reminderTime = reminderTime
        self.deadline = deadline
        self.projectId = projectId
        self.areaId = areaId
        self.headingId = headingId
        self.tagIds = tagIds
        self.checklist = checklist
        self.repeatRule = repeatRule
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.isTrashed = isTrashed
        self.trashedAt = trashedAt
        self.isLogged = isLogged
    }

    public var hasNotes: Bool {
        !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var hasChecklist: Bool {
        !checklist.isEmpty
    }

    public var isOpen: Bool {
        status == .open && !isTrashed
    }

    public var isCompletedOrCanceled: Bool {
        status != .open && !isTrashed
    }

    public func isDeadlineDueTodayOrOverdue(referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard isOpen, let deadline else { return false }
        return calendar.startOfDay(for: deadline) <= calendar.startOfDay(for: referenceDate)
    }

    public func isDeadlineOverdue(referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard isOpen, let deadline else { return false }
        return calendar.startOfDay(for: deadline) < calendar.startOfDay(for: referenceDate)
    }

    public func isDeadlineToday(referenceDate: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard isOpen, let deadline else { return false }
        return calendar.isDate(deadline, inSameDayAs: referenceDate)
    }

    public func daysUntilDeadline(referenceDate: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let deadline else { return nil }
        let start = calendar.startOfDay(for: referenceDate)
        let end = calendar.startOfDay(for: deadline)
        return calendar.dateComponents([.day], from: start, to: end).day
    }
}

public struct Project: Codable, Identifiable, Hashable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var areaId: UUID?
    public var status: ItemStatus
    public var schedule: ScheduleKind
    public var deadline: Date?
    public var tagIds: [UUID]
    public var sortOrder: Int
    public var createdAt: Date
    public var completedAt: Date?
    public var isTrashed: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        areaId: UUID? = nil,
        status: ItemStatus = .open,
        schedule: ScheduleKind = .anytime,
        deadline: Date? = nil,
        tagIds: [UUID] = [],
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        isTrashed: Bool = false
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.areaId = areaId
        self.status = status
        self.schedule = schedule
        self.deadline = deadline
        self.tagIds = tagIds
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.isTrashed = isTrashed
    }
}

public struct Area: Codable, Identifiable, Hashable {
    public var id: UUID
    public var title: String
    public var tagIds: [UUID]
    public var sortOrder: Int
    public var isCollapsed: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        tagIds: [UUID] = [],
        sortOrder: Int = 0,
        isCollapsed: Bool = false
    ) {
        self.id = id
        self.title = title
        self.tagIds = tagIds
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
    }
}

public struct CalendarEventItem: Codable, Identifiable, Hashable {
    public var id: String
    public var title: String
    public var startDate: Date
    public var endDate: Date
    public var isAllDay: Bool
    public var calendarName: String
    public var colorHex: String

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        calendarName: String = "Calendar",
        colorHex: String = "#1D8BF8"
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarName = calendarName
        self.colorHex = colorHex
    }
}

public enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum LogCompletedTiming: String, Codable, CaseIterable, Identifiable {
    case immediately
    case daily
    case manually

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .immediately: return "Immediately"
        case .daily: return "Daily"
        case .manually: return "Manually"
        }
    }
}

public struct AppSettings: Codable, Hashable {
    public var appearance: AppearanceMode
    public var logCompletedTiming: LogCompletedTiming
    public var showCalendarEvents: Bool
    public var enabledCalendarIdentifiers: [String]
    public var useSampleCalendarEvents: Bool
    public var showSidebarCounts: Bool
    public var groupTodayByProject: Bool
    public var quickEntryDefaultToInbox: Bool
    public var hasInitializedSampleData: Bool

    public init(
        appearance: AppearanceMode = .system,
        logCompletedTiming: LogCompletedTiming = .immediately,
        showCalendarEvents: Bool = true,
        enabledCalendarIdentifiers: [String] = [],
        useSampleCalendarEvents: Bool = true,
        showSidebarCounts: Bool = true,
        groupTodayByProject: Bool = false,
        quickEntryDefaultToInbox: Bool = true,
        hasInitializedSampleData: Bool = false
    ) {
        self.appearance = appearance
        self.logCompletedTiming = logCompletedTiming
        self.showCalendarEvents = showCalendarEvents
        self.enabledCalendarIdentifiers = enabledCalendarIdentifiers
        self.useSampleCalendarEvents = useSampleCalendarEvents
        self.showSidebarCounts = showSidebarCounts
        self.groupTodayByProject = groupTodayByProject
        self.quickEntryDefaultToInbox = quickEntryDefaultToInbox
        self.hasInitializedSampleData = hasInitializedSampleData
    }
}

public struct DatabaseSnapshot: Codable, Hashable {
    public var areas: [Area]
    public var projects: [Project]
    public var headings: [Heading]
    public var tags: [Tag]
    public var todos: [TodoItem]
    public var settings: AppSettings

    public init(
        areas: [Area] = [],
        projects: [Project] = [],
        headings: [Heading] = [],
        tags: [Tag] = [],
        todos: [TodoItem] = [],
        settings: AppSettings = AppSettings()
    ) {
        self.areas = areas
        self.projects = projects
        self.headings = headings
        self.tags = tags
        self.todos = todos
        self.settings = settings
    }
}

public struct VirtualUpcomingItem: Identifiable, Hashable {
    public let id: String
    public let sourceTodoId: UUID
    public let title: String
    public let date: Date
    public let projectId: UUID?
    public let areaId: UUID?
    public let tagIds: [UUID]
    public let repeatRule: RepeatRule
}

public enum SearchResultKind: Hashable {
    case smartList(SmartList)
    case area(UUID)
    case project(UUID)
    case heading(projectId: UUID, headingId: UUID)
    case tag(UUID)
    case todo(todoId: UUID, projectId: UUID?, isLogged: Bool)
}

public struct SearchResult: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let kind: SearchResultKind
    public let score: Int

    public init(id: String, title: String, subtitle: String, kind: SearchResultKind, score: Int) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.score = score
    }
}
