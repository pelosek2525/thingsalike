import Foundation

public enum RecurrenceEngine {
    public static func nextDate(
        from baseDate: Date,
        rule: RepeatRule,
        calendar: Calendar = .current
    ) -> Date? {
        let start = calendar.startOfDay(for: baseDate)
        let candidate: Date?

        switch rule.frequency {
        case .daily:
            candidate = calendar.date(byAdding: .day, value: rule.interval, to: start)

        case .weekly:
            if rule.weekdays.isEmpty {
                candidate = calendar.date(byAdding: .day, value: rule.interval * 7, to: start)
            } else {
                let sortedDays = Set(rule.weekdays).sorted()
                let currentWeekday = calendar.component(.weekday, from: start)
                if let laterThisWeek = sortedDays.first(where: { $0 > currentWeekday }) {
                    let delta = laterThisWeek - currentWeekday
                    candidate = calendar.date(byAdding: .day, value: delta, to: start)
                } else if let firstDay = sortedDays.first {
                    let deltaToEndOfWeek = 7 - currentWeekday
                    let weeksGap = max(0, rule.interval - 1) * 7
                    candidate = calendar.date(byAdding: .day, value: deltaToEndOfWeek + weeksGap + firstDay, to: start)
                } else {
                    candidate = calendar.date(byAdding: .day, value: rule.interval * 7, to: start)
                }
            }

        case .monthly:
            if let targetDay = rule.dayOfMonth,
               let nextMonth = calendar.date(byAdding: .month, value: rule.interval, to: start) {
                var comps = calendar.dateComponents([.year, .month], from: nextMonth)
                let range = calendar.range(of: .day, in: .month, for: nextMonth)
                comps.day = min(targetDay, range?.count ?? targetDay)
                candidate = calendar.date(from: comps)
            } else {
                candidate = calendar.date(byAdding: .month, value: rule.interval, to: start)
            }

        case .yearly:
            candidate = calendar.date(byAdding: .year, value: rule.interval, to: start)
        }

        guard let result = candidate else { return nil }
        if let endDate = rule.endDate, calendar.startOfDay(for: result) > calendar.startOfDay(for: endDate) {
            return nil
        }
        return calendar.startOfDay(for: result)
    }

    public static func baseDate(for todo: TodoItem, referenceDate: Date = Date(), calendar: Calendar = .current) -> Date {
        switch todo.schedule {
        case .date(let d): return calendar.startOfDay(for: d)
        case .today, .evening: return calendar.startOfDay(for: referenceDate)
        default: return calendar.startOfDay(for: referenceDate)
        }
    }

    public static func virtualUpcomingOccurrences(
        for todos: [TodoItem],
        horizonDays: Int = 60,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [VirtualUpcomingItem] {
        let todayStart = calendar.startOfDay(for: referenceDate)
        guard let horizonEnd = calendar.date(byAdding: .day, value: horizonDays, to: todayStart) else {
            return []
        }

        var results: [VirtualUpcomingItem] = []

        for todo in todos where todo.isOpen {
            guard let rule = todo.repeatRule, rule.mode == .onSchedule else { continue }
            var cursor = baseDate(for: todo, referenceDate: referenceDate, calendar: calendar)
            var count = 0
            while count < 24 {
                guard let next = nextDate(from: cursor, rule: rule, calendar: calendar) else { break }
                if next > horizonEnd { break }
                if next > todayStart {
                    let key = "\(todo.id.uuidString)-\(Int(next.timeIntervalSince1970))"
                    results.append(
                        VirtualUpcomingItem(
                            id: key,
                            sourceTodoId: todo.id,
                            title: todo.title,
                            date: next,
                            projectId: todo.projectId,
                            areaId: todo.areaId,
                            tagIds: todo.tagIds,
                            repeatRule: rule
                        )
                    )
                }
                cursor = next
                count += 1
            }
        }

        return results.sorted { $0.date < $1.date }
    }
}
