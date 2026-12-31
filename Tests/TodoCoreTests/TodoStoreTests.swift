import XCTest
@testable import TodoCore

@MainActor
final class TodoStoreTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() async throws {
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("menubar-todo-tests-\(UUID().uuidString)")
            .appendingPathComponent("todos.json")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    private func type(_ text: String, into store: TodoStore) -> UUID? {
        guard let id = store.editingID else { return nil }
        store.setTitle(text, for: id)
        return store.commit(id)
    }

    func testPlusThenReturnChainsRows() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        XCTAssertNotNil(store.editingID)

        _ = type("Buy milk", into: store)
        _ = type("Call the dentist", into: store)

        // Two saved rows plus the fresh empty row that is now focused.
        XCTAssertEqual(store.openItems.map(\.title), ["Buy milk", "Call the dentist", ""])
        XCTAssertEqual(store.openCount, 2)
        XCTAssertEqual(store.editingID, store.openItems.last?.id)
    }

    func testReturnOnEmptyRowEndsTheRun() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        _ = type("One", into: store)
        let next = type("", into: store)

        XCTAssertNil(next)
        XCTAssertNil(store.editingID)
        XCTAssertEqual(store.items.map(\.title), ["One"])
    }

    func testEscapeDropsEmptyRow() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        store.endEditing()
        XCTAssertTrue(store.items.isEmpty)
    }

    func testPlusWhileEmptyRowOpenReusesIt() {
        let store = TodoStore(fileURL: fileURL)
        let a = store.beginNew()
        let b = store.beginNew()
        XCTAssertEqual(a, b)
        XCTAssertEqual(store.items.count, 1)
    }

    func testNewRowGoesAfterOpenItemsAndBeforeDoneOnes() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        _ = type("A", into: store)
        _ = type("B", into: store)
        store.endEditing()
        store.toggle(store.items[0].id)  // A done

        store.beginNew()
        _ = type("C", into: store)
        store.endEditing()

        XCTAssertEqual(store.openItems.map(\.title), ["B", "C"])
        XCTAssertEqual(store.completedItems.map(\.title), ["A"])
    }

    func testReturnInsertsDirectlyBelowEditedRow() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        _ = type("A", into: store)
        _ = type("B", into: store)
        store.endEditing()

        store.editingID = store.items[0].id  // edit A
        _ = type("A edited", into: store)

        XCTAssertEqual(store.items.map(\.title), ["A edited", "", "B"])
    }

    func testToggleAndCompletedToday() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        _ = type("A", into: store)
        store.endEditing()
        let id = store.items[0].id

        store.toggle(id)
        XCTAssertEqual(store.completedToday().map(\.id), [id])
        XCTAssertEqual(store.openCount, 0)

        store.toggle(id)
        XCTAssertTrue(store.completedItems.isEmpty)
        XCTAssertNil(store.items[0].completedAt)
    }

    func testPersistsBetweenLaunches() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        _ = type("Renew passport", into: store)
        _ = type("Book a haircut", into: store)  // leaves an empty row open
        store.toggle(store.items[1].id)

        let reopened = TodoStore(fileURL: fileURL)
        XCTAssertEqual(reopened.items.map(\.title), ["Renew passport", "Book a haircut"])
        XCTAssertEqual(reopened.items.map(\.isDone), [false, true])
    }

    func testDeleteAndClearCompleted() {
        let store = TodoStore(fileURL: fileURL)
        store.beginNew()
        _ = type("A", into: store)
        _ = type("B", into: store)
        _ = type("C", into: store)
        store.endEditing()

        store.delete(store.items[0].id)
        store.toggle(store.items[0].id)  // B done
        store.clearCompleted()
        XCTAssertEqual(store.items.map(\.title), ["C"])
    }
}

@MainActor
final class TimingTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()
    private let en = Locale(identifier: "en_US")

    private func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    func testDurationLabels() {
        XCTAssertEqual(TodoFormat.duration(20), "<1m")
        XCTAssertEqual(TodoFormat.duration(12 * 60), "12m")
        XCTAssertEqual(TodoFormat.duration(3 * 3600 + 20 * 60), "3h 20m")
        XCTAssertEqual(TodoFormat.duration(3 * 3600), "3h")
        XCTAssertEqual(TodoFormat.duration(2 * 86400 + 4 * 3600 + 59), "2d 4h")
        XCTAssertEqual(TodoFormat.duration(2 * 86400 + 5 * 60), "2d")
        XCTAssertEqual(TodoFormat.duration(17 * 86400), "2w 3d")
    }

    func testDayLabels() {
        let now = date("2026-12-30 09:00")  // a Wednesday
        XCTAssertEqual(TodoFormat.day(date("2026-12-30 23:00"), now: now, calendar: cal, locale: en), "Today")
        XCTAssertEqual(TodoFormat.day(date("2026-12-31 00:00"), now: now, calendar: cal, locale: en), "Tomorrow")
        XCTAssertEqual(TodoFormat.day(date("2026-12-29 00:00"), now: now, calendar: cal, locale: en), "Yesterday")
        XCTAssertEqual(TodoFormat.day(date("2027-01-02 00:00"), now: now, calendar: cal, locale: en), "Sat")
        XCTAssertEqual(TodoFormat.day(date("2026-12-20 00:00"), now: now, calendar: cal, locale: en), "Dec 20")
        XCTAssertEqual(TodoFormat.day(date("2027-01-12 00:00"), now: now, calendar: cal, locale: en), "Jan 12, 2027")
    }

    func testTimeToCompleteAndLateness() {
        var t = Todo(title: "x", createdAt: date("2026-12-30 09:00"))
        XCTAssertNil(t.timeToComplete)
        t.isDone = true
        t.completedAt = date("2026-12-30 12:20")
        XCTAssertEqual(t.timeToComplete, 3 * 3600 + 20 * 60)
        XCTAssertNil(t.daysLate(calendar: cal))

        t.dueDate = date("2026-12-30 00:00")
        XCTAssertEqual(t.daysLate(calendar: cal), 0)
        t.completedAt = date("2027-01-01 08:00")
        XCTAssertEqual(t.daysLate(calendar: cal), 2)
    }

    func testOverdue() {
        let t = Todo(title: "x", dueDate: date("2026-12-29 00:00"))
        XCTAssertTrue(t.isOverdue(now: date("2026-12-30 09:00"), calendar: cal))
        XCTAssertFalse(t.isOverdue(now: date("2026-12-29 23:00"), calendar: cal))
    }

    func testCreatedAtIsWhenFirstSaved() async throws {
        let store = TodoStore(fileURL: nil)
        let id = store.beginNew()
        let opened = store.items[0].createdAt
        try await Task.sleep(nanoseconds: 50_000_000)
        store.setTitle("Later", for: id)
        store.commit(id)
        XCTAssertGreaterThan(store.items[0].createdAt, opened)
    }

    func testDueDateIsStoredAsStartOfDay() {
        let store = TodoStore(fileURL: nil)
        let id = store.beginNew()
        store.setTitle("Pay rent", for: id)
        store.endEditing()
        store.setDueDate(date("2027-01-01 15:45"), for: id, calendar: cal)
        XCTAssertEqual(store.items[0].dueDate, date("2027-01-01 00:00"))
        store.setDueDate(nil, for: id)
        XCTAssertNil(store.items[0].dueDate)
    }
}

@MainActor
final class ReorderTests: XCTestCase {
    private func store(_ titles: [String]) -> TodoStore {
        let s = TodoStore(fileURL: nil)
        s.beginNew()
        for t in titles {
            s.setTitle(t, for: s.editingID!)
            s.commit(s.editingID!)
        }
        s.endEditing()
        return s
    }
    private func id(_ s: TodoStore, _ t: String) -> UUID { s.items.first { $0.title == t }!.id }

    func testMoveDownAndUp() {
        let s = store(["A", "B", "C", "D"])
        s.move(id(s, "A"), to: id(s, "C"))
        XCTAssertEqual(s.items.map(\.title), ["B", "C", "A", "D"])
        s.move(id(s, "D"), to: id(s, "B"))
        XCTAssertEqual(s.items.map(\.title), ["D", "B", "C", "A"])
    }

    func testMoveStepSkipsDoneItems() {
        let s = store(["A", "B", "C"])
        s.toggle(id(s, "B"))  // B done, stays in place in `items`
        s.moveStep(id(s, "C"), by: -1)
        XCTAssertEqual(s.openItems.map(\.title), ["C", "A"])
        s.moveStep(id(s, "C"), by: -1)  // already first: no change
        XCTAssertEqual(s.openItems.map(\.title), ["C", "A"])
    }

    func testOrderPersists() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("mt-reorder-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let s = TodoStore(fileURL: url)
        s.beginNew()
        for t in ["A", "B", "C"] { s.setTitle(t, for: s.editingID!); s.commit(s.editingID!) }
        s.endEditing()
        s.move(id(s, "C"), to: id(s, "A"))
        XCTAssertEqual(TodoStore(fileURL: url).items.map(\.title), ["C", "A", "B"])
    }
}
