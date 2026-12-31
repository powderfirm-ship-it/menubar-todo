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
