import SwiftUI
import ThingsCore

// MARK: - Mini Calendar Grid (shared by Jump Start & Deadline Popovers)

struct MiniCalendarGrid: View {
    @Binding var displayedMonth: Date
    var selectedDate: Date?
    var onSelectDate: (Date) -> Void

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    private var weekdayHeaders: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(first + $0) % 7] }
    }

    private var monthDays: [Date?] {
        let comps = calendar.dateComponents([.year, .month], from: displayedMonth)
        guard let firstOfMonth = calendar.date(from: comps),
              let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                cells.append(date)
            }
        }
        return cells
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(ThingsTheme.monthYearFormatter.string(from: displayedMonth))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ThingsTheme.primaryText)
                Spacer()
                Button {
                    if let prev = calendar.date(byAdding: .month, value: -1, to: displayedMonth) {
                        displayedMonth = prev
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ThingsTheme.secondaryText)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)

                Button {
                    if let next = calendar.date(byAdding: .month, value: 1, to: displayedMonth) {
                        displayedMonth = next
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ThingsTheme.secondaryText)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { _, sym in
                    Text(sym)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(ThingsTheme.tertiaryText)
                        .frame(height: 16)
                }

                ForEach(Array(monthDays.enumerated()), id: \.offset) { _, optDate in
                    if let date = optDate {
                        let isToday = calendar.isDateInToday(date)
                        let isSelected = selectedDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
                        Button {
                            onSelectDate(calendar.startOfDay(for: date))
                        } label: {
                            Text("\(calendar.component(.day, from: date))")
                                .font(.system(size: 11.5, weight: isToday || isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? .white : (isToday ? ThingsTheme.upcomingPink : ThingsTheme.primaryText))
                                .frame(width: 24, height: 22)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(isSelected ? ThingsTheme.thingsBlue : (isToday ? ThingsTheme.upcomingPink.opacity(0.12) : Color.clear))
                                )
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 22)
                    }
                }
            }
        }
    }
}

// MARK: - Jump Start ("When") Popover

struct JumpStartPopover: View {
    let currentSchedule: ScheduleKind
    let currentReminder: Date?
    let onApply: (ScheduleKind, Date?, Bool) -> Void
    let onDismiss: () -> Void

    @State private var query = ""
    @State private var displayedMonth = Date()
    @State private var showReminderPicker = false
    @State private var reminderTime: Date
    @FocusState private var queryFocused: Bool

    init(
        currentSchedule: ScheduleKind,
        currentReminder: Date?,
        onApply: @escaping (ScheduleKind, Date?, Bool) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.currentSchedule = currentSchedule
        self.currentReminder = currentReminder
        self.onApply = onApply
        self.onDismiss = onDismiss
        let defaultTime = currentReminder ?? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        _reminderTime = State(initialValue: defaultTime)
        _showReminderPicker = State(initialValue: currentReminder != nil)
    }

    private var parsed: ParsedSchedule? {
        NaturalDateParser.parse(query)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("When")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)

            TextField("Type a date (e.g. \"tom\", \"wed 8pm\")", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 6).fill(ThingsTheme.calendarBoxBackground))
                .focused($queryFocused)
                .onSubmit {
                    if let parsed {
                        onApply(parsed.schedule, parsed.reminderTime, parsed.reminderTime != nil)
                        onDismiss()
                    }
                }

            if let parsed {
                Button {
                    onApply(parsed.schedule, parsed.reminderTime, parsed.reminderTime != nil)
                    onDismiss()
                } label: {
                    HStack {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11))
                            .foregroundStyle(ThingsTheme.thingsBlue)
                        Text(parsed.displayLabel)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(ThingsTheme.primaryText)
                        Spacer()
                        Text("↩")
                            .font(.system(size: 11))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.todoSelection.opacity(0.6)))
                }
                .buttonStyle(.plain)
            } else {
                VStack(spacing: 1) {
                    popoverRow(title: "Today") {
                        Image(systemName: "star.fill").foregroundStyle(ThingsTheme.todayYellow)
                    } action: {
                        onApply(.today, showReminderPicker ? mergeTime(on: Date()) : nil, showReminderPicker)
                        onDismiss()
                    }

                    popoverRow(title: "This Evening") {
                        EveningMoonIcon(size: 13)
                    } action: {
                        onApply(.evening, showReminderPicker ? mergeTime(on: Date()) : nil, showReminderPicker)
                        onDismiss()
                    }
                }

                Divider()

                MiniCalendarGrid(
                    displayedMonth: $displayedMonth,
                    selectedDate: currentSchedule.scheduledDate
                ) { selectedDate in
                    onApply(.date(selectedDate), showReminderPicker ? mergeTime(on: selectedDate) : nil, showReminderPicker)
                    onDismiss()
                }

                Divider()

                popoverRow(title: "Someday") {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(ThingsTheme.somedayOlive)
                } action: {
                    onApply(.someday, nil, true)
                    onDismiss()
                }

                if showReminderPicker {
                    HStack {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(ThingsTheme.upcomingPink)
                        DatePicker("", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .controlSize(.small)
                        Spacer()
                        Button("Remove") {
                            showReminderPicker = false
                            onApply(currentSchedule, nil, true)
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(ThingsTheme.secondaryText)
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                } else {
                    popoverRow(title: "Add Reminder") {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(ThingsTheme.secondaryText)
                    } action: {
                        showReminderPicker = true
                    }
                }

                Button("Clear") {
                    onApply(.anytime, nil, true)
                    onDismiss()
                }
                .font(.system(size: 12.5))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.calendarBoxBackground))
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(width: 228)
        .onAppear {
            queryFocused = true
        }
    }

    private func mergeTime(on day: Date) -> Date {
        let cal = Calendar.current
        let timeComps = cal.dateComponents([.hour, .minute], from: reminderTime)
        var dayComps = cal.dateComponents([.year, .month, .day], from: day)
        dayComps.hour = timeComps.hour
        dayComps.minute = timeComps.minute
        return cal.date(from: dayComps) ?? day
    }

    private func popoverRow<Icon: View>(title: String, @ViewBuilder icon: () -> Icon, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon()
                    .frame(width: 16, height: 16)
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(ThingsTheme.primaryText)
                Spacer()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Deadline Popover

struct DeadlinePopover: View {
    let currentDeadline: Date?
    let onSelect: (Date?) -> Void
    let onDismiss: () -> Void

    @State private var displayedMonth = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Deadline")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)

            HStack(spacing: 6) {
                quickButton("Today") {
                    onSelect(Calendar.current.startOfDay(for: Date()))
                    onDismiss()
                }
                quickButton("Tomorrow") {
                    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))
                    onSelect(tomorrow)
                    onDismiss()
                }
                quickButton("+1 Week") {
                    let next = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: Date()))
                    onSelect(next)
                    onDismiss()
                }
            }

            Divider()

            MiniCalendarGrid(
                displayedMonth: $displayedMonth,
                selectedDate: currentDeadline
            ) { date in
                onSelect(date)
                onDismiss()
            }

            if currentDeadline != nil {
                Button("Clear Deadline") {
                    onSelect(nil)
                    onDismiss()
                }
                .font(.system(size: 12.5))
                .foregroundStyle(ThingsTheme.upcomingPink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.calendarBoxBackground))
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(width: 228)
    }

    private func quickButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ThingsTheme.primaryText)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.calendarBoxBackground))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tag Picker Popover

struct TagPickerPopover: View {
    @Environment(ThingsStore.self) private var store
    let selectedTagIds: Set<UUID>
    let onToggleTag: (UUID) -> Void

    @State private var searchText = ""
    @FocusState private var isFocused: Bool

    private var filteredTags: [Tag] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = store.tags.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if q.isEmpty { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tags")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)

            TextField("Filter or create tag…", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(ThingsTheme.calendarBoxBackground))
                .focused($isFocused)
                .onSubmit {
                    let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let tag = store.createOrFindTag(named: trimmed)
                    onToggleTag(tag.id)
                    searchText = ""
                }

            ScrollView {
                VStack(spacing: 1) {
                    ForEach(filteredTags) { tag in
                        let checked = selectedTagIds.contains(tag.id)
                        Button {
                            onToggleTag(tag.id)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: checked ? "checkmark.circle.fill" : "tag")
                                    .font(.system(size: 12))
                                    .foregroundStyle(checked ? ThingsTheme.thingsBlue : ThingsTheme.secondaryText)
                                Text(tag.name)
                                    .font(.system(size: 13))
                                    .foregroundStyle(ThingsTheme.primaryText)
                                Spacer()
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty && !store.tags.contains(where: { $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }) {
                        Button {
                            let tag = store.createOrFindTag(named: trimmed)
                            onToggleTag(tag.id)
                            searchText = ""
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(ThingsTheme.thingsBlue)
                                Text("Create \"\(trimmed)\"")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(ThingsTheme.thingsBlue)
                                Spacer()
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 200)
        }
        .padding(12)
        .frame(width: 220)
        .onAppear { isFocused = true }
    }
}

// MARK: - Quick Move Popover

struct MovePopover: View {
    @Environment(ThingsStore.self) private var store
    let onSelect: (MoveDestination) -> Void
    let onDismiss: () -> Void

    @State private var query = ""
    @FocusState private var isFocused: Bool

    private struct DestRow: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let destination: MoveDestination
        let isHeading: Bool
    }

    private var rows: [DestRow] {
        var list: [DestRow] = [
            DestRow(id: "inbox", title: "Inbox", subtitle: "", destination: .inbox, isHeading: false)
        ]
        for area in store.sortedAreas() {
            list.append(DestRow(id: "area-\(area.id)", title: area.title, subtitle: "Area", destination: .area(area.id), isHeading: false))
            for project in store.projects(in: area.id) {
                list.append(DestRow(id: "proj-\(project.id)", title: project.title, subtitle: area.title, destination: .project(project.id), isHeading: false))
                for heading in store.headings(in: project.id) {
                    list.append(DestRow(id: "hd-\(heading.id)", title: heading.title, subtitle: project.title, destination: .heading(projectId: project.id, headingId: heading.id), isHeading: true))
                }
            }
        }
        for project in store.standaloneProjects() {
            list.append(DestRow(id: "proj-\(project.id)", title: project.title, subtitle: "Project", destination: .project(project.id), isHeading: false))
            for heading in store.headings(in: project.id) {
                list.append(DestRow(id: "hd-\(heading.id)", title: heading.title, subtitle: project.title, destination: .heading(projectId: project.id, headingId: heading.id), isHeading: true))
            }
        }

        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return list }
        return list.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.subtitle.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Move")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)

            TextField("Filter lists…", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(ThingsTheme.calendarBoxBackground))
                .focused($isFocused)
                .onSubmit {
                    if let first = rows.first {
                        onSelect(first.destination)
                        onDismiss()
                    }
                }

            ScrollView {
                VStack(spacing: 1) {
                    ForEach(rows) { row in
                        Button {
                            onSelect(row.destination)
                            onDismiss()
                        } label: {
                            HStack(spacing: 8) {
                                switch row.destination {
                                case .inbox:
                                    SmartListIcon(.inbox, size: 13)
                                case .area:
                                    AreaCubeIcon(size: 13)
                                case .project(let pid):
                                    ProgressPieView(progress: store.projectProgress(projectId: pid), size: 13)
                                case .heading:
                                    Image(systemName: "text.alignleft")
                                        .font(.system(size: 11))
                                        .foregroundStyle(ThingsTheme.thingsBlue)
                                }
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(row.title)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(row.isHeading ? ThingsTheme.thingsBlue : ThingsTheme.primaryText)
                                    if !row.subtitle.isEmpty {
                                        Text(row.subtitle)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(ThingsTheme.tertiaryText)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .padding(.leading, row.isHeading ? 14 : 0)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 240)
        }
        .padding(12)
        .frame(width: 240)
        .onAppear { isFocused = true }
    }
}

// MARK: - Repeat Rule Popover

struct RepeatPopover: View {
    let currentRule: RepeatRule?
    let onApply: (RepeatRule?) -> Void
    let onDismiss: () -> Void

    @State private var mode: RepeatMode
    @State private var frequency: RepeatFrequency
    @State private var interval: Int
    @State private var weekdays: Set<Int>

    init(currentRule: RepeatRule?, onApply: @escaping (RepeatRule?) -> Void, onDismiss: @escaping () -> Void) {
        self.currentRule = currentRule
        self.onApply = onApply
        self.onDismiss = onDismiss
        _mode = State(initialValue: currentRule?.mode ?? .onSchedule)
        _frequency = State(initialValue: currentRule?.frequency ?? .weekly)
        _interval = State(initialValue: currentRule?.interval ?? 1)
        _weekdays = State(initialValue: Set(currentRule?.weekdays ?? []))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Repeat")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ThingsTheme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .center)

            Picker("", selection: $mode) {
                ForEach(RepeatMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: 6) {
                Text("Every")
                    .font(.system(size: 12.5))
                TextField("1", value: $interval, format: .number)
                    .frame(width: 40)
                    .textFieldStyle(.roundedBorder)
                Picker("", selection: $frequency) {
                    ForEach(RepeatFrequency.allCases) { freq in
                        Text(interval == 1 ? freq.displayName : freq.pluralDisplayName).tag(freq)
                    }
                }
                .labelsHidden()
            }

            if frequency == .weekly {
                let symbols = Calendar.current.shortWeekdaySymbols
                HStack(spacing: 3) {
                    ForEach(1...7, id: \.self) { day in
                        let selected = weekdays.contains(day)
                        Button {
                            if selected { weekdays.remove(day) } else { weekdays.insert(day) }
                        } label: {
                            Text(String(symbols[day - 1].prefix(1)))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(selected ? .white : ThingsTheme.primaryText)
                                .frame(width: 24, height: 24)
                                .background(
                                    Circle().fill(selected ? ThingsTheme.thingsBlue : ThingsTheme.calendarBoxBackground)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }

            HStack(spacing: 8) {
                if currentRule != nil {
                    Button("Stop") {
                        onApply(nil)
                        onDismiss()
                    }
                    .foregroundStyle(ThingsTheme.upcomingPink)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                Spacer()
                Button("Save") {
                    let rule = RepeatRule(
                        frequency: frequency,
                        interval: max(1, interval),
                        weekdays: frequency == .weekly ? Array(weekdays).sorted() : [],
                        mode: mode
                    )
                    onApply(rule)
                    onDismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(12)
        .frame(width: 240)
    }
}

// MARK: - New List Popover (Sidebar footer "+ New List")

struct NewListPopover: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button {
                let areaId: UUID?
                if case .area(let aid) = windowState.selection {
                    areaId = aid
                } else {
                    areaId = nil
                }
                let proj = store.createProject(title: "New Project", areaId: areaId)
                windowState.navigate(to: .project(proj.id))
                onDismiss()
            } label: {
                HStack(spacing: 10) {
                    ProgressPieView(progress: 0, size: 15, color: ThingsTheme.thingsBlue)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("New Project")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(ThingsTheme.primaryText)
                        Text("Define a goal and organize to-dos into headings.")
                            .font(.system(size: 11))
                            .foregroundStyle(ThingsTheme.secondaryText)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()

            Button {
                let area = store.createArea(title: "New Area")
                windowState.navigate(to: .area(area.id))
                onDismiss()
            } label: {
                HStack(spacing: 10) {
                    AreaCubeIcon(size: 15, color: ThingsTheme.thingsBlue)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("New Area")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(ThingsTheme.primaryText)
                        Text("Group projects and to-dos by responsibility.")
                            .font(.system(size: 11))
                            .foregroundStyle(ThingsTheme.secondaryText)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(6)
        .frame(width: 280)
    }
}
