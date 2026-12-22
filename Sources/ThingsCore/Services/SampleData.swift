import Foundation

public enum SampleData {
    // Stable IDs so UI and tests can target exact 1:1 reference items
    public static let familyAreaId = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
    public static let workAreaId = UUID(uuidString: "10000000-0000-0000-0000-000000000002")!
    public static let hobbiesAreaId = UUID(uuidString: "10000000-0000-0000-0000-000000000003")!

    public static let vacationInRomeId = UUID(uuidString: "20000000-0000-0000-0000-000000000001")!
    public static let buyNewCarId = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
    public static let throwPartyForEveId = UUID(uuidString: "20000000-0000-0000-0000-000000000003")!
    public static let preparePresentationId = UUID(uuidString: "20000000-0000-0000-0000-000000000004")!
    public static let onboardJamesId = UUID(uuidString: "20000000-0000-0000-0000-000000000005")!
    public static let attendConferenceId = UUID(uuidString: "20000000-0000-0000-0000-000000000006")!
    public static let orderTeamShirtsId = UUID(uuidString: "20000000-0000-0000-0000-000000000007")!
    public static let learnBasicItalianId = UUID(uuidString: "20000000-0000-0000-0000-000000000008")!
    public static let runMarathonId = UUID(uuidString: "20000000-0000-0000-0000-000000000009")!

    public static let importantTagId = UUID(uuidString: "30000000-0000-0000-0000-000000000001")!
    public static let dianeTagId = UUID(uuidString: "30000000-0000-0000-0000-000000000002")!
    public static let errandsTagId = UUID(uuidString: "30000000-0000-0000-0000-000000000003")!

    public static let slidesHeadingId = UUID(uuidString: "40000000-0000-0000-0000-000000000001")!
    public static let preparationHeadingId = UUID(uuidString: "40000000-0000-0000-0000-000000000002")!
    public static let facilitiesHeadingId = UUID(uuidString: "40000000-0000-0000-0000-000000000003")!

    public static func makeSnapshot(referenceDate: Date = Date(), calendar: Calendar = .current) -> DatabaseSnapshot {
        let todayStart = calendar.startOfDay(for: referenceDate)
        let inDays: (Int) -> Date = { days in
            calendar.date(byAdding: .day, value: days, to: todayStart) ?? todayStart
        }

        // Areas
        let areas: [Area] = [
            Area(id: familyAreaId, title: "Family", sortOrder: 0),
            Area(id: workAreaId, title: "Work", sortOrder: 1),
            Area(id: hobbiesAreaId, title: "Hobbies", sortOrder: 2)
        ]

        // Tags
        let tags: [Tag] = [
            Tag(id: importantTagId, name: "Important", shortcutKey: "1"),
            Tag(id: dianeTagId, name: "Diane", shortcutKey: "2"),
            Tag(id: errandsTagId, name: "Errands", shortcutKey: "3")
        ]

        // Projects (exact match to sidebar in screenshot)
        let projects: [Project] = [
            // Family
            Project(id: vacationInRomeId, title: "Vacation in Rome", notes: "Flights confirmed. Need to finalize hotels, museum passes, and restaurant list.", areaId: familyAreaId, sortOrder: 0),
            Project(id: buyNewCarId, title: "Buy a New Car", notes: "Compare hybrid and electric wagons within budget.", areaId: familyAreaId, sortOrder: 1),
            Project(id: throwPartyForEveId, title: "Throw Party for Eve", notes: "Saturday evening surprise dinner for 18 guests.", areaId: familyAreaId, sortOrder: 2),
            // Work
            Project(
                id: preparePresentationId,
                title: "Prepare Presentation",
                notes: "Keep the talk and slides simple: what are the three things about this that everyone should remember?",
                areaId: workAreaId,
                tagIds: [importantTagId, dianeTagId],
                sortOrder: 0
            ),
            Project(id: onboardJamesId, title: "Onboard James", notes: "First-month checklist for James joining the product design team.", areaId: workAreaId, sortOrder: 1),
            Project(id: attendConferenceId, title: "Attend Conference", notes: "Annual design systems summit.", areaId: workAreaId, sortOrder: 2),
            Project(id: orderTeamShirtsId, title: "Order Team T-Shirts", notes: "Collect sizes and send final artwork to printer.", areaId: workAreaId, sortOrder: 3),
            // Hobbies
            Project(id: learnBasicItalianId, title: "Learn Basic Italian", notes: "Focus on travel phrases before the Rome trip.", areaId: hobbiesAreaId, sortOrder: 0),
            Project(id: runMarathonId, title: "Run a Marathon", notes: "16-week training plan building up to race day.", areaId: hobbiesAreaId, sortOrder: 1)
        ]

        // Headings in Prepare Presentation
        let headings: [Heading] = [
            Heading(id: slidesHeadingId, projectId: preparePresentationId, title: "Slides and notes", sortOrder: 0),
            Heading(id: preparationHeadingId, projectId: preparePresentationId, title: "Preparation", sortOrder: 1),
            Heading(id: facilitiesHeadingId, projectId: preparePresentationId, title: "Facilities", sortOrder: 2)
        ]

        let todos: [TodoItem] = [
            // INBOX (exact count: 2)
            TodoItem(
                title: "Check out new espresso grinder reviews",
                notes: "Compare Baratza Encore ESP vs Fellow Opus.",
                schedule: .inbox,
                sortOrder: 0
            ),
            TodoItem(
                title: "Send invoice for Q4 advisory",
                schedule: .inbox,
                sortOrder: 1
            ),

            // TODAY — Daytime (5 items) + This Evening (3 items) = 8 total, 1 deadline today
            TodoItem(
                title: "Borrow Sarah's travel guide",
                schedule: .today,
                projectId: vacationInRomeId,
                sortOrder: 0
            ),
            TodoItem(
                title: "Finish expense report",
                notes: "Include hotel receipt and train tickets.",
                schedule: .today,
                deadline: todayStart,
                areaId: workAreaId,
                sortOrder: 1
            ),
            TodoItem(
                title: "Review quarterly data with Olivia",
                notes: "Verify slide 6 numbers match the finance spreadsheet.",
                schedule: .today,
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                sortOrder: 2
            ),
            TodoItem(
                title: "Organize catering",
                schedule: .today,
                areaId: workAreaId,
                sortOrder: 3
            ),
            TodoItem(
                title: "Get car inspected",
                schedule: .today,
                areaId: familyAreaId,
                tagIds: [errandsTagId],
                sortOrder: 4
            ),

            // TODAY — This Evening (3 items)
            TodoItem(
                title: "Book a hotel room",
                schedule: .evening,
                projectId: vacationInRomeId,
                sortOrder: 0
            ),
            TodoItem(
                title: "Read article about nutrition",
                notes: "Saved from Runner's World: fueling strategy for long runs.",
                schedule: .evening,
                projectId: runMarathonId,
                sortOrder: 1
            ),
            TodoItem(
                title: "Buy party decorations",
                notes: "Keep the palette warm gold and white.",
                schedule: .evening,
                projectId: throwPartyForEveId,
                checklist: [
                    ChecklistItem(title: "String lights", isCompleted: true, sortOrder: 0),
                    ChecklistItem(title: "Linen napkins", isCompleted: false, sortOrder: 1),
                    ChecklistItem(title: "Brass candle holders", isCompleted: false, sortOrder: 2),
                    ChecklistItem(title: "Menu cards", isCompleted: false, sortOrder: 3)
                ],
                sortOrder: 2
            ),

            // PREPARE PRESENTATION — Slides and notes
            TodoItem(
                title: "Revise introduction",
                notes: "Open with a brief customer story before showing the roadmap.",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                sortOrder: 0
            ),
            TodoItem(
                title: "Simplify slide layouts",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                sortOrder: 1
            ),
            // Note: "Review quarterly data with Olivia" is already added above under Today + slidesHeadingId
            TodoItem(
                title: "Print handouts for attendees",
                schedule: .date(inDays(5)),
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                sortOrder: 3
            ),

            // PREPARE PRESENTATION — Preparation
            TodoItem(
                title: "Email John for presentation tips",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: preparationHeadingId,
                sortOrder: 0
            ),
            TodoItem(
                title: "Check out book recommendations",
                notes: "Resonate by Nancy Duarte and Presentation Zen.",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: preparationHeadingId,
                sortOrder: 1
            ),
            TodoItem(
                title: "Time a full rehearsal",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: preparationHeadingId,
                tagIds: [importantTagId],
                sortOrder: 2
            ),
            TodoItem(
                title: "Do a practice run with Eric",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: preparationHeadingId,
                tagIds: [dianeTagId],
                sortOrder: 3
            ),
            TodoItem(
                title: "Confirm presentation time",
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: preparationHeadingId,
                tagIds: [importantTagId],
                sortOrder: 4
            ),

            // PREPARE PRESENTATION — Completed items (~43% progress pie matching screenshot!)
            TodoItem(
                title: "Draft presentation outline",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                completedAt: inDays(-3),
                isLogged: true
            ),
            TodoItem(
                title: "Gather customer quotes",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                completedAt: inDays(-2),
                isLogged: true
            ),
            TodoItem(
                title: "Export product demo video",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: slidesHeadingId,
                completedAt: inDays(-1),
                isLogged: true
            ),
            TodoItem(
                title: "Collect feedback from Diane",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: preparationHeadingId,
                tagIds: [dianeTagId],
                completedAt: inDays(-1),
                isLogged: true
            ),
            TodoItem(
                title: "Book main auditorium",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: facilitiesHeadingId,
                completedAt: inDays(-4),
                isLogged: true
            ),
            TodoItem(
                title: "Test projector and wireless mic",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: facilitiesHeadingId,
                completedAt: inDays(-2),
                isLogged: true
            ),
            TodoItem(
                title: "Arrange seating layout with facilities",
                status: .completed,
                schedule: .anytime,
                projectId: preparePresentationId,
                headingId: facilitiesHeadingId,
                completedAt: inDays(-2),
                isLogged: true
            ),

            // OTHER PROJECTS — Open & completed items for realistic progress pies
            TodoItem(title: "Book Colosseum tickets", schedule: .date(inDays(2)), projectId: vacationInRomeId, sortOrder: 1),
            TodoItem(title: "Confirm airport transfer", schedule: .anytime, projectId: vacationInRomeId, sortOrder: 2),
            TodoItem(title: "Passport renewal check", status: .completed, schedule: .anytime, projectId: vacationInRomeId, completedAt: inDays(-5), isLogged: true),
            TodoItem(title: "Schedule test drives", schedule: .date(inDays(3)), projectId: buyNewCarId, sortOrder: 0),
            TodoItem(title: "Compare insurance quotes", schedule: .anytime, projectId: buyNewCarId, sortOrder: 1),
            TodoItem(title: "Define budget range", status: .completed, schedule: .anytime, projectId: buyNewCarId, completedAt: inDays(-6), isLogged: true),
            TodoItem(title: "Confirm guest list", status: .completed, schedule: .anytime, projectId: throwPartyForEveId, completedAt: inDays(-3), isLogged: true),
            TodoItem(title: "Order birthday cake", schedule: .date(inDays(1)), projectId: throwPartyForEveId, sortOrder: 1),
            TodoItem(title: "Create Figma access for James", status: .completed, schedule: .anytime, projectId: onboardJamesId, completedAt: inDays(-1), isLogged: true),
            TodoItem(title: "Set up welcome lunch", schedule: .date(inDays(1)), projectId: onboardJamesId, sortOrder: 1),
            TodoItem(title: "Pair on design critique", schedule: .anytime, projectId: onboardJamesId, sortOrder: 2),
            TodoItem(title: "Reserve conference hotel", schedule: .date(inDays(4)), projectId: attendConferenceId, sortOrder: 0),
            TodoItem(title: "Review speaker schedule", schedule: .anytime, projectId: attendConferenceId, sortOrder: 1),
            TodoItem(title: "Pick fabric color", status: .completed, schedule: .anytime, projectId: orderTeamShirtsId, completedAt: inDays(-4), isLogged: true),
            TodoItem(title: "Collect remaining team sizes", schedule: .anytime, projectId: orderTeamShirtsId, sortOrder: 1),
            TodoItem(title: "Practice Italian greetings", schedule: .date(inDays(2)), projectId: learnBasicItalianId, repeatRule: RepeatRule(frequency: .daily, interval: 1, mode: .onSchedule), sortOrder: 0),
            TodoItem(title: "Buy new running shoes", schedule: .anytime, projectId: runMarathonId, sortOrder: 1),
            TodoItem(title: "Sunday 14 km easy run", schedule: .date(inDays(6)), projectId: runMarathonId, repeatRule: RepeatRule(frequency: .weekly, interval: 1, weekdays: [1], mode: .onSchedule), sortOrder: 2),

            // SOMEDAY items
            TodoItem(title: "Learn how to make sourdough bread", schedule: .someday, areaId: hobbiesAreaId, sortOrder: 0),
            TodoItem(title: "Plan summer sailing trip", schedule: .someday, areaId: familyAreaId, sortOrder: 1),
            TodoItem(title: "Reorganize home office bookshelf", schedule: .someday, sortOrder: 2)
        ]

        let settings = AppSettings(hasInitializedSampleData: true)
        return DatabaseSnapshot(
            areas: areas,
            projects: projects,
            headings: headings,
            tags: tags,
            todos: todos,
            settings: settings
        )
    }

    public static func sampleCalendarEvents(referenceDate: Date = Date(), calendar: Calendar = .current) -> [CalendarEventItem] {
        let today = calendar.startOfDay(for: referenceDate)
        let at: (Int, Int, Int) -> Date = { dayOffset, hour, minute in
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        return [
            // Today (exact 1:1 events from screenshot)
            CalendarEventItem(id: "sample-all-day-1", title: "Marc's birthday", startDate: today, endDate: today, isAllDay: true, calendarName: "Personal", colorHex: "#3478F6"),
            CalendarEventItem(id: "sample-today-1", title: "Hit the gym with Alex", startDate: at(0, 7, 0), endDate: at(0, 8, 0), calendarName: "Personal", colorHex: "#3478F6"),
            CalendarEventItem(id: "sample-today-2", title: "Coffee with Sarah", startDate: at(0, 8, 30), endDate: at(0, 9, 15), calendarName: "Personal", colorHex: "#3478F6"),
            CalendarEventItem(id: "sample-today-3", title: "Team meeting", startDate: at(0, 11, 0), endDate: at(0, 12, 0), calendarName: "Work", colorHex: "#E88B2B"),
            CalendarEventItem(id: "sample-today-4", title: "Budget review", startDate: at(0, 15, 30), endDate: at(0, 16, 30), calendarName: "Work", colorHex: "#E88B2B"),

            // Tomorrow & Upcoming
            CalendarEventItem(id: "sample-tom-1", title: "Design critique", startDate: at(1, 10, 0), endDate: at(1, 11, 0), calendarName: "Work", colorHex: "#E88B2B"),
            CalendarEventItem(id: "sample-tom-2", title: "Lunch with Diane", startDate: at(1, 12, 30), endDate: at(1, 13, 30), calendarName: "Personal", colorHex: "#3478F6"),
            CalendarEventItem(id: "sample-d2-1", title: "Dentist appointment", startDate: at(2, 9, 0), endDate: at(2, 10, 0), calendarName: "Personal", colorHex: "#3478F6"),
            CalendarEventItem(id: "sample-d4-1", title: "Q4 Presentation Dry Run", startDate: at(4, 14, 0), endDate: at(4, 15, 30), calendarName: "Work", colorHex: "#E88B2B")
        ]
    }
}
