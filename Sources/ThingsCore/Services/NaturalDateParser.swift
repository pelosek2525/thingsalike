import Foundation

public struct ParsedSchedule: Equatable, Hashable {
    public let schedule: ScheduleKind
    public let reminderTime: Date?
    public let displayLabel: String

    public init(schedule: ScheduleKind, reminderTime: Date? = nil, displayLabel: String) {
        self.schedule = schedule
        self.reminderTime = reminderTime
        self.displayLabel = displayLabel
    }
}

public enum NaturalDateParser {
    private static let wordNumbers: [String: Int] = [
        "one": 1, "a": 1, "an": 1, "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
        "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20,
        "thirty": 30,
        "jeden": 1, "jedna": 1, "dva": 2, "dve": 2, "tri": 3, "ctyri": 4, "pet": 5,
        "sest": 6, "sedm": 7, "osm": 8, "devet": 9, "deset": 10
    ]

    private static let weekdayMap: [String: Int] = [
        // English (Calendar weekday: 1=Sun, 2=Mon, ..., 7=Sat)
        "sunday": 1, "sun": 1, "su": 1,
        "monday": 2, "mon": 2, "mo": 2,
        "tuesday": 3, "tue": 3, "tues": 3, "tu": 3,
        "wednesday": 4, "wed": 4, "we": 4,
        "thursday": 5, "thu": 5, "thur": 5, "thurs": 5, "th": 5,
        "friday": 6, "fri": 6, "fr": 6,
        "saturday": 7, "sat": 7, "sa": 7,
        // Czech
        "nedele": 1, "nedeli": 1, "ne": 1,
        "pondeli": 2, "po": 2,
        "utery": 3, "ut": 3,
        "streda": 4, "stredu": 4, "st": 4,
        "ctvrtek": 5, "ct": 5,
        "patek": 6, "pa": 6,
        "sobota": 7, "sobotu": 7, "so": 7
    ]

    private static let monthMap: [String: Int] = [
        "january": 1, "jan": 1, "ja": 1, "leden": 1, "ledna": 1,
        "february": 2, "feb": 2, "fe": 2, "unor": 2, "unora": 2,
        "march": 3, "mar": 3, "brezen": 3, "brezna": 3,
        "april": 4, "apr": 4, "ap": 4, "duben": 4, "dubna": 4,
        "may": 5, "kveten": 5, "kvetna": 5,
        "june": 6, "jun": 6, "cerven": 6, "cervna": 6,
        "july": 7, "jul": 7, "cervenec": 7, "cervence": 7,
        "august": 8, "aug": 8, "au": 8, "srpen": 8, "srpna": 8,
        "september": 9, "sep": 9, "sept": 9, "zari": 9,
        "october": 10, "oct": 10, "oc": 10, "rijen": 10, "rijna": 10,
        "november": 11, "nov": 11, "no": 11, "listopad": 11, "listopadu": 11,
        "december": 12, "dec": 12, "de": 12, "prosinec": 12, "prosince": 12
    ]

    public static func parse(
        _ rawInput: String,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> ParsedSchedule? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = normalizeDiacritics(trimmed.lowercased())
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)

        // Extract optional time component (e.g. "8pm", "8:30 pm", "14:00", "9am")
        var extractedTime: (hour: Int, minute: Int)?
        var datePart = normalized

        // Pattern: optional "at " or "v " + hour(:minute)? + optional am/pm
        let timeRegex = try? NSRegularExpression(
            pattern: "(?:^|\\s)(?:at\\s+|v\\s+)?(\\d{1,2})(?::(\\d{2}))?\\s*(am|pm)(?:$|\\s)",
            options: .caseInsensitive
        )
        let time24Regex = try? NSRegularExpression(
            pattern: "(?:^|\\s)(?:at\\s+|v\\s+)?([01]?\\d|2[0-3]):([0-5]\\d)(?:$|\\s)",
            options: .caseInsensitive
        )

        if let regex = timeRegex,
           let match = regex.firstMatch(in: datePart, range: NSRange(datePart.startIndex..., in: datePart)),
           let hourRange = Range(match.range(at: 1), in: datePart),
           let ampmRange = Range(match.range(at: 3), in: datePart),
           var hour = Int(datePart[hourRange]) {
            let minute: Int
            if let minRange = Range(match.range(at: 2), in: datePart), let m = Int(datePart[minRange]) {
                minute = m
            } else {
                minute = 0
            }
            let ampm = datePart[ampmRange].lowercased()
            if ampm == "pm" && hour < 12 { hour += 12 }
            if ampm == "am" && hour == 12 { hour = 0 }
            if hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59 {
                extractedTime = (hour, minute)
                if let fullRange = Range(match.range, in: datePart) {
                    datePart.removeSubrange(fullRange)
                    datePart = datePart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        } else if let regex = time24Regex,
                  let match = regex.firstMatch(in: datePart, range: NSRange(datePart.startIndex..., in: datePart)),
                  let hourRange = Range(match.range(at: 1), in: datePart),
                  let minRange = Range(match.range(at: 2), in: datePart),
                  let hour = Int(datePart[hourRange]),
                  let minute = Int(datePart[minRange]) {
            extractedTime = (hour, minute)
            if let fullRange = Range(match.range, in: datePart) {
                datePart.removeSubrange(fullRange)
                datePart = datePart.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        // Remove trailing/leading connectors left over after stripping time
        datePart = datePart
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",")))

        if datePart.isEmpty, let time = extractedTime {
            guard let reminder = makeDate(on: referenceDate, hour: time.hour, minute: time.minute, calendar: calendar) else {
                return nil
            }
            let effectiveDate = reminder > referenceDate ? referenceDate : (calendar.date(byAdding: .day, value: 1, to: referenceDate) ?? referenceDate)
            let finalReminder = makeDate(on: effectiveDate, hour: time.hour, minute: time.minute, calendar: calendar)
            let schedule: ScheduleKind = calendar.isDate(effectiveDate, inSameDayAs: referenceDate) ? .today : .date(calendar.startOfDay(for: effectiveDate))
            let dayText = calendar.isDate(effectiveDate, inSameDayAs: referenceDate) ? "Today" : "Tomorrow"
            return ParsedSchedule(
                schedule: schedule,
                reminderTime: finalReminder,
                displayLabel: "\(dayText) at \(formatTime(hour: time.hour, minute: time.minute))"
            )
        }

        // Parse datePart
        guard let baseSchedule = parseDateOnly(datePart, referenceDate: referenceDate, calendar: calendar) else {
            return nil
        }

        var reminderTime: Date?
        if let time = extractedTime {
            let targetDay: Date
            switch baseSchedule {
            case .today, .evening:
                targetDay = referenceDate
            case .date(let d):
                targetDay = d
            case .inbox, .anytime, .someday:
                targetDay = referenceDate
            }
            reminderTime = makeDate(on: targetDay, hour: time.hour, minute: time.minute, calendar: calendar)
        }

        let label = formatLabel(schedule: baseSchedule, reminder: reminderTime, referenceDate: referenceDate, calendar: calendar)
        return ParsedSchedule(schedule: baseSchedule, reminderTime: reminderTime, displayLabel: label)
    }

    private static func parseDateOnly(
        _ s: String,
        referenceDate: Date,
        calendar: Calendar
    ) -> ScheduleKind? {
        let todayStart = calendar.startOfDay(for: referenceDate)

        // Exact & prefix keywords
        if ["today", "tod", "to", "dnes", "dneska"].contains(s) {
            return .today
        }
        if ["this evening", "evening", "eve", "tonight", "ton", "dnes vecer", "vecer"].contains(s) {
            return .evening
        }
        if ["tomorrow", "tom", "tmrw", "tmr", "zitra"].contains(s) {
            return calendar.date(byAdding: .day, value: 1, to: todayStart).map { .date($0) }
        }
        if ["yesterday", "vcera"].contains(s) {
            return calendar.date(byAdding: .day, value: -1, to: todayStart).map { .date($0) }
        }
        if ["someday", "some", "later", "nekdy", "pozdeji"].contains(s) {
            return .someday
        }
        if ["anytime", "kdykoliv"].contains(s) {
            return .anytime
        }
        if ["next week", "pristi tyden"].contains(s) {
            return calendar.date(byAdding: .day, value: 7, to: todayStart).map { .date($0) }
        }
        if ["next month", "pristi mesic"].contains(s) {
            return calendar.date(byAdding: .month, value: 1, to: todayStart).map { .date($0) }
        }
        if ["next year", "pristi rok"].contains(s) {
            return calendar.date(byAdding: .year, value: 1, to: todayStart).map { .date($0) }
        }
        if ["this weekend", "weekend", "vikend"].contains(s) {
            return nextWeekday(7, after: todayStart, allowToday: true, calendar: calendar).map { .date($0) }
        }

        // ISO date yyyy-MM-dd
        if let match = firstMatch(s, pattern: "^(\\d{4})-(\\d{1,2})-(\\d{1,2})$"),
           let y = Int(match[1]), let m = Int(match[2]), let d = Int(match[3]),
           let date = calendar.date(from: DateComponents(year: y, month: m, day: d)) {
            return .date(calendar.startOfDay(for: date))
        }

        // Numeric European date: 13.11. or 13.11.2026 or 13/11
        if let match = firstMatch(s, pattern: "^(\\d{1,2})[./](\\d{1,2})(?:[./](\\d{2,4}))?\\.?$"),
           let day = Int(match[1]), let month = Int(match[2]),
           month >= 1 && month <= 12 && day >= 1 && day <= 31 {
            let explicitYear = match.count > 3 && !match[3].isEmpty ? Int(match[3]) : nil
            if let date = resolveDayMonth(day: day, month: month, year: explicitYear, referenceDate: todayStart, calendar: calendar) {
                return .date(date)
            }
        }

        // Shorthand relative: +5d, +2w, +1m, +1y
        if let match = firstMatch(s, pattern: "^\\+?(\\d+)\\s*([dwmy])$"),
           let amount = Int(match[1]) {
            switch match[2] {
            case "d": return calendar.date(byAdding: .day, value: amount, to: todayStart).map { .date($0) }
            case "w": return calendar.date(byAdding: .day, value: amount * 7, to: todayStart).map { .date($0) }
            case "m": return calendar.date(byAdding: .month, value: amount, to: todayStart).map { .date($0) }
            case "y": return calendar.date(byAdding: .year, value: amount, to: todayStart).map { .date($0) }
            default: break
            }
        }

        // Relative phrase: "in 4 days", "in four days", "za 3 dny", "2 weeks"
        if let match = firstMatch(s, pattern: "^(?:in|za)\\s+([a-z0-9]+)\\s*(d|day|days|den|dny|dnu|dni|w|week|weeks|tyden|tydny|tydnu|m|month|months|mesic|mesice|mesicu|y|year|years|rok|roky|roku)$") {
            let amount = parseNumber(match[1])
            let unit = match[2]
            if let amount {
                if unit.hasPrefix("d") {
                    return calendar.date(byAdding: .day, value: amount, to: todayStart).map { .date($0) }
                } else if unit.hasPrefix("w") || unit.hasPrefix("t") {
                    return calendar.date(byAdding: .day, value: amount * 7, to: todayStart).map { .date($0) }
                } else if unit.hasPrefix("m") {
                    return calendar.date(byAdding: .month, value: amount, to: todayStart).map { .date($0) }
                } else if unit.hasPrefix("y") || unit.hasPrefix("r") {
                    return calendar.date(byAdding: .year, value: amount, to: todayStart).map { .date($0) }
                }
            }
        }

        // "next <weekday>"
        if let match = firstMatch(s, pattern: "^(?:next|pristi)\\s+([a-z]+)$"),
           let weekday = weekdayMap[match[1]] {
            if let date = nextWeekday(weekday, after: todayStart, allowToday: false, forceNextWeek: true, calendar: calendar) {
                return .date(date)
            }
        }

        // Exact weekday or unambiguous weekday prefix ("sat", "wed", "thu")
        if let weekday = weekdayMap[s] {
            if let date = nextWeekday(weekday, after: todayStart, allowToday: false, calendar: calendar) {
                return .date(date)
            }
        }

        // "aug 1", "nov 13", "august 1 2027", "au 1"
        if let match = firstMatch(s, pattern: "^([a-z]+)\\s+(\\d{1,2})(?:st|nd|rd|th)?(?:,?\\s+(\\d{4}))?$"),
           let month = monthMap[match[1]],
           let day = Int(match[2]),
           day >= 1 && day <= 31 {
            let year = match.count > 3 && !match[3].isEmpty ? Int(match[3]) : nil
            if let date = resolveDayMonth(day: day, month: month, year: year, referenceDate: todayStart, calendar: calendar) {
                return .date(date)
            }
        }

        // "13 nov", "1 august 2027"
        if let match = firstMatch(s, pattern: "^(\\d{1,2})(?:st|nd|rd|th)?\\s+([a-z]+)(?:\\s+(\\d{4}))?$"),
           let day = Int(match[1]),
           let month = monthMap[match[2]],
           day >= 1 && day <= 31 {
            let year = match.count > 3 && !match[3].isEmpty ? Int(match[3]) : nil
            if let date = resolveDayMonth(day: day, month: month, year: year, referenceDate: todayStart, calendar: calendar) {
                return .date(date)
            }
        }

        // Partial prefix matching for instant Jump Start autocomplete (e.g. "tom" -> Tomorrow, "in fou" -> In 4 days)
        if s.count >= 2 {
            if "tomorrow".hasPrefix(s) {
                return calendar.date(byAdding: .day, value: 1, to: todayStart).map { .date($0) }
            }
            if "today".hasPrefix(s) {
                return .today
            }
            if "someday".hasPrefix(s) {
                return .someday
            }
            if "evening".hasPrefix(s) || "this evening".hasPrefix(s) {
                return .evening
            }
            for (name, weekday) in weekdayMap where name.count >= 4 && name.hasPrefix(s) {
                return nextWeekday(weekday, after: todayStart, allowToday: false, calendar: calendar).map { .date($0) }
            }
            // "in fou" -> in four days
            if let match = firstMatch(s, pattern: "^in\\s+([a-z0-9]+)$"),
               let prefix = wordNumbers.keys.first(where: { $0.hasPrefix(match[1]) && $0.count >= match[1].count }),
               let amount = wordNumbers[prefix] {
                return calendar.date(byAdding: .day, value: amount, to: todayStart).map { .date($0) }
            }
        }

        return nil
    }

    private static func parseNumber(_ token: String) -> Int? {
        if let n = Int(token) { return n }
        if let n = wordNumbers[token] { return n }
        if let key = wordNumbers.keys.first(where: { $0.hasPrefix(token) }) {
            return wordNumbers[key]
        }
        return nil
    }

    private static func nextWeekday(
        _ targetWeekday: Int,
        after reference: Date,
        allowToday: Bool,
        forceNextWeek: Bool = false,
        calendar: Calendar
    ) -> Date? {
        let currentWeekday = calendar.component(.weekday, from: reference)
        var delta = targetWeekday - currentWeekday
        if allowToday {
            if delta < 0 { delta += 7 }
        } else {
            if delta <= 0 { delta += 7 }
        }
        if forceNextWeek && delta < 7 {
            delta += 7
        }
        return calendar.date(byAdding: .day, value: delta, to: reference)
    }

    private static func resolveDayMonth(
        day: Int,
        month: Int,
        year: Int?,
        referenceDate: Date,
        calendar: Calendar
    ) -> Date? {
        let normalizedYear: Int
        if let y = year {
            normalizedYear = y < 100 ? (2000 + y) : y
        } else {
            normalizedYear = calendar.component(.year, from: referenceDate)
        }
        var comps = DateComponents(year: normalizedYear, month: month, day: day)
        guard var candidate = calendar.date(from: comps) else { return nil }
        // Validate day overflow (e.g. Feb 31)
        if calendar.component(.month, from: candidate) != month || calendar.component(.day, from: candidate) != day {
            return nil
        }
        if year == nil && calendar.startOfDay(for: candidate) < calendar.startOfDay(for: referenceDate) {
            comps.year = normalizedYear + 1
            if let nextYear = calendar.date(from: comps) {
                candidate = nextYear
            }
        }
        return calendar.startOfDay(for: candidate)
    }

    private static func makeDate(on base: Date, hour: Int, minute: Int, calendar: Calendar) -> Date? {
        var comps = calendar.dateComponents([.year, .month, .day], from: base)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return calendar.date(from: comps)
    }

    private static func formatTime(hour: Int, minute: Int) -> String {
        let comps = DateComponents(hour: hour, minute: minute)
        guard let date = Calendar.current.date(from: comps) else { return "\(hour):\(String(format: "%02d", minute))" }
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    public static func formatLabel(
        schedule: ScheduleKind,
        reminder: Date?,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let base: String
        switch schedule {
        case .inbox: base = "Inbox"
        case .today: base = "Today"
        case .evening: base = "This Evening"
        case .anytime: base = "Anytime"
        case .someday: base = "Someday"
        case .date(let date):
            let start = calendar.startOfDay(for: date)
            let todayStart = calendar.startOfDay(for: referenceDate)
            if calendar.isDate(start, inSameDayAs: todayStart) {
                base = "Today"
            } else if let tmr = calendar.date(byAdding: .day, value: 1, to: todayStart),
                      calendar.isDate(start, inSameDayAs: tmr) {
                base = "Tomorrow"
            } else {
                let formatter = DateFormatter()
                let days = calendar.dateComponents([.day], from: todayStart, to: start).day ?? 0
                if days > 0 && days < 7 {
                    formatter.dateFormat = "EEEE, MMM d"
                } else {
                    formatter.dateFormat = "EEE, MMM d"
                }
                base = formatter.string(from: start)
            }
        }

        if let reminder {
            let formatter = DateFormatter()
            formatter.dateFormat = "h:mm a"
            return "\(base) at \(formatter.string(from: reminder))"
        }
        return base
    }

    private static func firstMatch(_ input: String, pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: input, range: NSRange(input.startIndex..., in: input)) else {
            return nil
        }
        var groups: [String] = []
        for idx in 0..<match.numberOfRanges {
            if let range = Range(match.range(at: idx), in: input) {
                groups.append(String(input[range]))
            } else {
                groups.append("")
            }
        }
        return groups
    }

    private static func normalizeDiacritics(_ input: String) -> String {
        input.folding(options: .diacriticInsensitive, locale: .current)
    }
}
