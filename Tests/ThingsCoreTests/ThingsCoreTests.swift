import XCTest
@testable import ThingsCore

final class ThingsCoreTests: XCTestCase {
    private var fixedCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        fixedCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @MainActor
    private func makeTempStore(loadSample: Bool = false, referenceDate: Date? = nil) -> (ThingsStore, URL) {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ThingsAlikeTests-\(UUID().uuidString)")
        let fileURL = tempDir.appendingPathComponent("database.json")
        let persistence = PersistenceService(fileURL: fileURL)
        let ref = referenceDate ?? makeDate(year: 2026, month: 12, day: 22)
        let store = ThingsStore(
            persistence: persistence,
            calendarService: CalendarService(),
            reminderService: ReminderService(),
            referenceDateProvider: { ref },
            loadSampleIfEmpty: loadSample
        )
        return (store, tempDir)
    }

    // MARK: - NaturalDateParser

    func testNaturalDateParserKeywords() {
        let ref = makeDate(year: 2026, month: 12, day: 22) // Tuesday
        let cal = fixedCalendar

        XCTAssertEqual(NaturalDateParser.parse("today", referenceDate: ref, calendar: cal)?.schedule, .today)
        XCTAssertEqual(NaturalDateParser.parse("tod", referenceDate: ref, calendar: cal)?.schedule, .today)
        XCTAssertEqual(NaturalDateParser.parse("dnes", referenceDate: ref, calendar: cal)?.schedule, .today)
        XCTAssertEqual(NaturalDateParser.parse("this evening", referenceDate: ref, calendar: cal)?.schedule, .evening)
        XCTAssertEqual(NaturalDateParser.parse("tonight", referenceDate: ref, calendar: cal)?.schedule, .evening)
        XCTAssertEqual(NaturalDateParser.parse("someday", referenceDate: ref, calendar: cal)?.schedule, .someday)
        XCTAssertEqual(NaturalDateParser.parse("nekdy", referenceDate: ref, calendar: cal)?.schedule, .someday)
    }

    func testNaturalDateParserTomorrowAndRelative() {
        let ref = makeDate(year: 2026, month: 12, day: 22)
        let cal = fixedCalendar

        let tomorrow = NaturalDateParser.parse("tom", referenceDate: ref, calendar: cal)
        XCTAssertEqual(tomorrow?.schedule, .date(makeDate(year: 2026, month: 12, day: 23, hour: 0)))

        let inFour = NaturalDateParser.parse("in four days", referenceDate: ref, calendar: cal)
        XCTAssertEqual(inFour?.schedule, .date(makeDate(year: 2026, month: 12, day: 26, hour: 0)))

        let inFourPrefix = NaturalDateParser.parse("in fou", referenceDate: ref, calendar: cal)
        XCTAssertEqual(inFourPrefix?.schedule, .date(makeDate(year: 2026, month: 12, day: 26, hour: 0)))

        let plus5 = NaturalDateParser.parse("+5d", referenceDate: ref, calendar: cal)
        XCTAssertEqual(plus5?.schedule, .date(makeDate(year: 2026, month: 12, day: 27, hour: 0)))
    }

    func testNaturalDateParserMonthDayAndTime() {
        let ref = makeDate(year: 2026, month: 12, day: 22) // Tuesday
        let cal = fixedCalendar

        let nov13 = NaturalDateParser.parse("nov 13", referenceDate: ref, calendar: cal)
        XCTAssertEqual(nov13?.schedule, .date(makeDate(year: 2027, month: 11, day: 13, hour: 0)))

        let czDate = NaturalDateParser.parse("13.11.", referenceDate: ref, calendar: cal)
        XCTAssertEqual(czDate?.schedule, .date(makeDate(year: 2027, month: 11, day: 13, hour: 0)))

        let wed8pm = NaturalDateParser.parse("wed 8pm", referenceDate: ref, calendar: cal)
        XCTAssertEqual(wed8pm?.schedule, .date(makeDate(year: 2026, month: 12, day: 23, hour: 0)))
        XCTAssertNotNil(wed8pm?.reminderTime)
        if let rem = wed8pm?.reminderTime {
            XCTAssertEqual(cal.component(.hour, from: rem), 20)
            XCTAssertEqual(cal.component(.minute, from: rem), 0)
        }

        let tomorrow930 = NaturalDateParser.parse("tomorrow 9:30am", referenceDate: ref, calendar: cal)
        XCTAssertEqual(tomorrow930?.schedule, .date(makeDate(year: 2026, month: 12, day: 23, hour: 0)))
        if let rem = tomorrow930?.reminderTime {
            XCTAssertEqual(cal.component(.hour, from: rem), 9)
            XCTAssertEqual(cal.component(.minute, from: rem), 30)
        }
    }

    // MARK: - Sample Data 1:1 Screenshot Verification

    @MainActor
    func testSampleDataMatchesReferenceScreenshotCounts() {
        let (store, tempDir) = makeTempStore(loadSample: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        XCTAssertEqual(store.inboxCount, 2)
        XCTAssertEqual(store.todayCount, 8)
        XCTAssertEqual(store.todayDeadlineCount, 1)

        XCTAssertEqual(store.sortedAreas().map(\.title), ["Family", "Work", "Hobbies"])

        let headings = store.headings(in: SampleData.preparePresentationId)
        XCTAssertEqual(headings.map(\.title), ["Slides and notes", "Preparation", "Facilities"])

        let progress = store.projectProgress(projectId: SampleData.preparePresentationId)
        XCTAssertGreaterThan(progress, 0.35)
        XCTAssertLessThan(progress, 0.55)
    }

    // MARK: - Store CRUD, Filters, Undo/Redo, Checklist Paste, Recurrence

    @MainActor
    func testStoreCRUDAndUndoRedo() {
        let (store, tempDir) = makeTempStore(loadSample: false)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let task = store.createTodo(title: "Write launch blog", schedule: .today)
        XCTAssertEqual(store.todayCount, 1)
        XCTAssertTrue(store.canUndo)

        store.undo()
        XCTAssertEqual(store.todayCount, 0)
        XCTAssertTrue(store.canRedo)

        store.redo()
        XCTAssertEqual(store.todayCount, 1)

        store.setTodoStatus(task.id, status: .completed)
        XCTAssertEqual(store.todayCount, 0)
        XCTAssertEqual(store.logbookTodos().count, 1)
    }

    @MainActor
    func testChecklistPasteConversion() {
        let (store, tempDir) = makeTempStore(loadSample: false)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let task = store.createTodo(title: "Pack bag", schedule: .anytime)
        let pasted = """
        - Passport
        * Chargers
        • Headphones
        1. Travel adapter
        """
        store.appendChecklistFromPastedText(pasted, to: task.id)
        let updated = store.todo(by: task.id)
        XCTAssertEqual(updated?.checklist.map(\.title), ["Passport", "Chargers", "Headphones", "Travel adapter"])
    }

    @MainActor
    func testRepeatingTaskCompletionAndVirtualUpcoming() {
        let ref = makeDate(year: 2026, month: 12, day: 22)
        let (store, tempDir) = makeTempStore(loadSample: false, referenceDate: ref)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let task = store.createTodo(title: "Weekly review", schedule: .date(ref))
        store.updateTodo(task.id) {
            $0.repeatRule = RepeatRule(frequency: .weekly, interval: 1, mode: .onSchedule)
        }

        let virtual = store.virtualUpcomingOccurrences(horizonDays: 30)
        XCTAssertGreaterThanOrEqual(virtual.count, 3)

        store.toggleComplete(task.id)
        let logged = store.logbookTodos()
        XCTAssertEqual(logged.count, 1)
        let active = store.todo(by: task.id)
        XCTAssertEqual(active?.status, .open)
        XCTAssertNotEqual(active?.schedule, .date(ref))
    }

    @MainActor
    func testQuickFindAndPersistenceRoundTrip() throws {
        let (store, tempDir) = makeTempStore(loadSample: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let results = store.search(query: "present")
        XCTAssertTrue(results.contains { $0.title == "Prepare Presentation" })

        let exported = try store.exportJSON()
        let decoded = try store.persistence.importData(exported)
        XCTAssertEqual(decoded.areas.count, store.areas.count)
        XCTAssertEqual(decoded.projects.count, store.projects.count)
        XCTAssertEqual(decoded.todos.count, store.todos.count)

        store.saveNow()
        let reloaded = store.persistence.load()
        XCTAssertEqual(reloaded?.todos.count, store.todos.count)
    }

    @MainActor
    func testHeadingDeleteAndTrashRestore() {
        let (store, tempDir) = makeTempStore(loadSample: false)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let proj = store.createProject(title: "Launch")
        let heading = store.createHeading(in: proj.id, title: "Phase 1")
        let task = store.createTodo(title: "Test build", schedule: .anytime, projectId: proj.id, headingId: heading.id)

        store.deleteHeading(heading.id, deleteTasks: false)
        XCTAssertNil(store.todo(by: task.id)?.headingId)
        XCTAssertEqual(store.todo(by: task.id)?.projectId, proj.id)

        store.trashTodos([task.id])
        XCTAssertEqual(store.trashCount, 1)
        store.restoreTodoFromTrash(task.id)
        XCTAssertEqual(store.trashCount, 0)
    }
}
