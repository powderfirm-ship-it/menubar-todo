import Combine
import Foundation

public struct Todo: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var isDone: Bool
    /// When the to-do was first saved.
    public var createdAt: Date
    public var completedAt: Date?
    /// Optional deadline, stored as the start of the due day.
    public var dueDate: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        isDone: Bool = false,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        dueDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.isDone = isDone
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.dueDate = dueDate
    }

    /// How long it took from creation to being checked off.
    public var timeToComplete: TimeInterval? {
        guard isDone, let completedAt else { return nil }
        return max(0, completedAt.timeIntervalSince(createdAt))
    }

    /// Whole days past the due day it was completed (0 or less = on time).
    public func daysLate(calendar: Calendar = .current) -> Int? {
        guard isDone, let completedAt, let dueDate else { return nil }
        let due = calendar.startOfDay(for: dueDate)
        let done = calendar.startOfDay(for: completedAt)
        return calendar.dateComponents([.day], from: due, to: done).day
    }

    public func isOverdue(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !isDone, let dueDate else { return false }
        return calendar.startOfDay(for: now) > calendar.startOfDay(for: dueDate)
    }
}

/// Holds the to-dos, the row being edited, and saves everything as JSON.
///
/// Editing model: a new to-do is a real item with an empty title. Whenever
/// editing moves away from a row (to another row, or to nothing), that row is
/// dropped if its title is still empty. Pressing Return on a row (`commit`)
/// saves it and opens a fresh row right below it.
@MainActor
public final class TodoStore: ObservableObject {
    @Published public private(set) var items: [Todo]

    /// The row whose text field is open, if any.
    @Published public var editingID: UUID? {
        didSet {
            if let old = oldValue, old != editingID { tidy(old) }
        }
    }

    private let fileURL: URL?
    /// Rows opened with + / Return that haven't been saved with text yet.
    private var unsaved: Set<UUID> = []

    public init(fileURL: URL? = TodoStore.defaultFileURL) {
        self.fileURL = fileURL
        self.items = Self.load(from: fileURL)
    }

    /// In-memory store with the given items (screenshots, previews). Never saves.
    public init(items: [Todo]) {
        self.fileURL = nil
        self.items = items
    }

    /// ~/Library/Application Support/MenubarTodo/todos.json
    public nonisolated static var defaultFileURL: URL? {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("MenubarTodo", isDirectory: true)
            .appendingPathComponent("todos.json")
    }

    // MARK: Queries

    public var openItems: [Todo] { items.filter { !$0.isDone } }

    /// Open to-dos that have text (the empty row being typed doesn't count).
    public var openCount: Int { openItems.filter { !$0.title.isBlank }.count }

    /// Most recently completed first.
    public var completedItems: [Todo] {
        items.filter(\.isDone).sorted {
            ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
        }
    }

    public func completedToday(now: Date = Date(), calendar: Calendar = .current) -> [Todo] {
        completedItems.filter {
            calendar.isDate($0.completedAt ?? .distantPast, inSameDayAs: now)
        }
    }

    public func title(for id: UUID) -> String {
        items.first { $0.id == id }?.title ?? ""
    }

    // MARK: Editing

    /// Opens an empty row and focuses it. With `after`, the row goes directly
    /// below that item; otherwise it goes at the end of the open list.
    @discardableResult
    public func beginNew(after id: UUID? = nil) -> UUID {
        // Pressing + while an empty new row is already open just keeps it.
        if id == nil, let current = editingID, title(for: current).isBlank {
            return current
        }
        let todo = Todo(title: "")
        unsaved.insert(todo.id)
        let insertAt: Int
        if let id, let i = index(of: id) {
            insertAt = i + 1
        } else if let lastOpen = items.lastIndex(where: { !$0.isDone }) {
            insertAt = lastOpen + 1
        } else {
            insertAt = 0
        }
        items.insert(todo, at: insertAt)
        editingID = todo.id
        return todo.id
    }

    public func setTitle(_ title: String, for id: UUID) {
        guard let i = index(of: id) else { return }
        items[i].title = title
    }

    /// Sets or clears the deadline. Only the day matters.
    public func setDueDate(_ date: Date?, for id: UUID, calendar: Calendar = .current) {
        guard let i = index(of: id) else { return }
        items[i].dueDate = date.map { calendar.startOfDay(for: $0) }
        save()
    }

    /// Return key. Saves the row and opens a new one below it. Return on an
    /// empty row ends the run instead (and removes the empty row).
    @discardableResult
    public func commit(_ id: UUID) -> UUID? {
        guard let i = index(of: id) else { return nil }
        let trimmed = items[i].title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            items.remove(at: i)
            if editingID == id { editingID = nil }
            save()
            return nil
        }
        items[i].title = trimmed
        markSaved(i)
        save()
        if items[i].isDone {
            editingID = nil
            return nil
        }
        return beginNew(after: id)
    }

    /// Esc / click away / panel closed.
    public func endEditing() {
        editingID = nil
        save()
    }

    // MARK: Changes

    public func toggle(_ id: UUID) {
        if editingID == id { editingID = nil }  // drops the row if it was blank
        guard let i = index(of: id) else { save(); return }
        items[i].isDone.toggle()
        items[i].completedAt = items[i].isDone ? Date() : nil
        save()
    }

    // MARK: Reordering

    /// Moves a to-do into another one's place (the order of active to-dos is
    /// the order of `items`). Moving down lands after the target, moving up
    /// lands before it, so dragging over rows swaps them one at a time.
    public func move(_ id: UUID, to targetID: UUID) {
        guard id != targetID, let from = index(of: id), let to = index(of: targetID) else { return }
        let item = items.remove(at: from)
        guard let target = index(of: targetID) else { items.insert(item, at: from); return }
        items.insert(item, at: from < to ? target + 1 : target)
        save()
    }

    /// Moves an active to-do one place up (-1) or down (+1) among active to-dos.
    public func moveStep(_ id: UUID, by offset: Int) {
        let open = openItems
        guard let i = open.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard open.indices.contains(j) else { return }
        move(id, to: open[j].id)
    }

    public func delete(_ id: UUID) {
        if editingID == id { editingID = nil }
        items.removeAll { $0.id == id }
        save()
    }

    public func clearCompleted() {
        items.removeAll(where: \.isDone)
        save()
    }

    // MARK: Persistence

    public func save() {
        guard let fileURL else { return }
        let toSave = items.filter { !$0.title.isBlank }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try Self.encoder.encode(toSave)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("MenubarTodo: failed to save to-dos: \(error)")
        }
    }

    private static func load(from url: URL?) -> [Todo] {
        guard let url, let data = try? Data(contentsOf: url) else { return [] }
        do {
            return try decoder.decode([Todo].self, from: data).filter { !$0.title.isBlank }
        } catch {
            NSLog("MenubarTodo: could not read \(url.path): \(error)")
            return []
        }
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    // MARK: Helpers

    private func index(of id: UUID) -> Int? {
        items.firstIndex { $0.id == id }
    }

    /// Called when editing leaves a row: drop it if blank, otherwise trim it.
    private func tidy(_ id: UUID) {
        guard let i = index(of: id) else { return }
        let trimmed = items[i].title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            items.remove(at: i)
            unsaved.remove(id)
        } else {
            if trimmed != items[i].title { items[i].title = trimmed }
            markSaved(i)
        }
    }

    /// The creation time is when a to-do first gets saved with text, not when
    /// its empty row was opened.
    private func markSaved(_ i: Int) {
        if unsaved.remove(items[i].id) != nil {
            items[i].createdAt = Date()
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}
