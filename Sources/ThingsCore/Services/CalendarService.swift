import Foundation
import EventKit

public struct CalendarSourceInfo: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let colorHex: String
}

@MainActor
public final class CalendarService {
    private let eventStore = EKEventStore()
    public private(set) var hasAccess: Bool = false

    public init() {
        refreshAuthorizationStatus()
    }

    public func refreshAuthorizationStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        hasAccess = (status == .fullAccess || status == .authorized)
    }

    public func requestAccess() async -> Bool {
        do {
            if #available(macOS 14.0, *) {
                let granted = try await eventStore.requestFullAccessToEvents()
                hasAccess = granted
                return granted
            } else {
                let granted = try await eventStore.requestAccess(to: .event)
                hasAccess = granted
                return granted
            }
        } catch {
            hasAccess = false
            return false
        }
    }

    public func availableCalendars() -> [CalendarSourceInfo] {
        refreshAuthorizationStatus()
        guard hasAccess else { return [] }
        return eventStore.calendars(for: .event).map { cal in
            CalendarSourceInfo(
                id: cal.calendarIdentifier,
                title: cal.title,
                colorHex: Self.hexString(from: cal.cgColor)
            )
        }
    }

    public func events(
        from startDate: Date,
        days: Int = 14,
        enabledCalendarIds: [String] = [],
        useSampleFallback: Bool = true
    ) -> [CalendarEventItem] {
        refreshAuthorizationStatus()
        let cal = Calendar.current
        let start = cal.startOfDay(for: startDate)
        guard let end = cal.date(byAdding: .day, value: days, to: start) else { return [] }

        if hasAccess {
            let allCalendars = eventStore.calendars(for: .event)
            let filtered = enabledCalendarIds.isEmpty
                ? allCalendars
                : allCalendars.filter { enabledCalendarIds.contains($0.calendarIdentifier) }
            let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: filtered.isEmpty ? nil : filtered)
            let fetched = eventStore.events(matching: predicate)
                .sorted { lhs, rhs in
                    if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay && !rhs.isAllDay }
                    return lhs.startDate < rhs.startDate
                }
                .map { event in
                    CalendarEventItem(
                        id: event.eventIdentifier ?? UUID().uuidString,
                        title: event.title ?? "Event",
                        startDate: event.startDate,
                        endDate: event.endDate,
                        isAllDay: event.isAllDay,
                        calendarName: event.calendar.title,
                        colorHex: Self.hexString(from: event.calendar.cgColor)
                    )
                }
            if !fetched.isEmpty {
                return fetched
            }
        }

        if useSampleFallback {
            return SampleData.sampleCalendarEvents(referenceDate: startDate)
        }
        return []
    }

    private static func hexString(from cgColor: CGColor?) -> String {
        guard let components = cgColor?.components, components.count >= 3 else {
            return "#1D8BF8"
        }
        let r = Int(max(0, min(1, components[0])) * 255)
        let g = Int(max(0, min(1, components[1])) * 255)
        let b = Int(max(0, min(1, components[2])) * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
