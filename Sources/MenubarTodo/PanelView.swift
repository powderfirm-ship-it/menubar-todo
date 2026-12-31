import AppKit
import SwiftUI
import TodoCore

struct PanelView: View {
    @EnvironmentObject private var store: TodoStore
    @EnvironmentObject private var state: PanelState
    @FocusState private var focusedID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TopStrip()
            HStack(alignment: .top, spacing: 18) {
                TodayTile()
                listColumn
            }
        }
        .padding(.top, 10)
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
        .frame(width: Theme.panelWidth, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous).fill(Theme.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.panelRadius, style: .continuous)
                .strokeBorder(Theme.edge, lineWidth: 0.5)
        )
        // Clicking empty space in the panel leaves the row being edited.
        .contentShape(Rectangle())
        .onTapGesture { if store.editingID != nil { store.endEditing() } }
        .fixedSize()
        .onChange(of: store.editingID) { _, id in
            // The new row's text field only exists after this update renders.
            DispatchQueue.main.async { focusedID = id }
        }
        .animation(.easeOut(duration: 0.12), value: store.items)
        .animation(.easeOut(duration: 0.12), value: state.tab)
    }

    private var rows: [Todo] {
        switch state.tab {
        // Done to-dos archive automatically; a just-checked one lingers in place briefly.
        case .list: store.items.filter { !$0.isDone || state.lingering.contains($0.id) }
        case .archive: store.completedItems
        }
    }

    @ViewBuilder
    private var listColumn: some View {
        let rows = rows
        if rows.isEmpty {
            EmptyStateView(tab: state.tab)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if state.tab == .archive {
                    HStack {
                        Text("Archive · \(rows.count)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                        Spacer()
                        Button("Clear") { store.clearCompleted() }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                }
                rowList(rows)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func rowList(_ rows: [Todo]) -> some View {
        let stack = VStack(spacing: Theme.rowSpacing) {
            ForEach(rows) { todo in
                TodoRow(todo: todo, focusedID: $focusedID)
                    .modifier(Reorderable(
                        todo: todo,
                        enabled: state.tab == .list && !todo.isDone && store.editingID != todo.id
                    ))
                    .id(todo.id)
            }
        }
        // A drop that lands between rows still ends the drag cleanly.
        .onDrop(of: [.text], delegate: EndDragDelegate(state: state))

        if rows.count > Theme.maxVisibleRows {
            ScrollingRows(
                rowCount: rows.count,
                lastID: rows.last?.id,
                editingID: store.editingID
            ) { stack }
        } else {
            stack
        }
    }
}

// MARK: - Reordering

/// Drag an active row onto another to move it there; rows swap live as you drag.
private struct Reorderable: ViewModifier {
    @EnvironmentObject private var store: TodoStore
    @EnvironmentObject private var state: PanelState
    let todo: Todo
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content
                .onDrag {
                    state.dragging = todo.id
                    // Dropped in another app, a row pastes as its text.
                    return NSItemProvider(object: todo.title as NSString)
                } preview: {
                    Text(todo.title)
                        .font(Theme.rowFont)
                        .foregroundStyle(Theme.primary)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(height: Theme.rowHeight)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.pill))
                }
                .onDrop(of: [.text], delegate: RowDropDelegate(target: todo, store: store, state: state))
        } else {
            content
        }
    }
}

private struct RowDropDelegate: DropDelegate {
    let target: Todo
    let store: TodoStore
    let state: PanelState

    func validateDrop(info: DropInfo) -> Bool { state.dragging != nil }

    func dropEntered(info: DropInfo) {
        guard let dragged = state.dragging, dragged != target.id, !target.isDone else { return }
        withAnimation(.easeOut(duration: 0.15)) { store.move(dragged, to: target.id) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        state.dragging = nil
        return true
    }
}

private struct EndDragDelegate: DropDelegate {
    let state: PanelState
    func validateDrop(info: DropInfo) -> Bool { state.dragging != nil }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
        state.dragging = nil
        return true
    }
}

// MARK: - Scrolling list

private struct ScrollMetrics: Equatable {
    var offset: CGFloat = 0
    var height: CGFloat = 0
}

/// Fixed-height list that fades at the edges with more rows beyond them, and
/// shows a "N more" pill when rows are hidden below.
private struct ScrollingRows<Content: View>: View {
    let rowCount: Int
    let lastID: UUID?
    let editingID: UUID?
    @ViewBuilder var content: Content

    @State private var metrics = ScrollMetrics()

    private let rowPitch = Theme.rowHeight + Theme.rowSpacing
    private var viewport: CGFloat {
        let n = CGFloat(Theme.maxVisibleRows)
        return n * Theme.rowHeight + (n - 1) * Theme.rowSpacing
    }

    private var hiddenAbove: Bool { metrics.offset > 2 }
    private var hiddenBelow: Int {
        let below = metrics.height - metrics.offset - viewport
        return below > 4 ? Int((below / rowPitch).rounded(.up)) : 0
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) { content }
            .scrollIndicators(.never)
            .frame(height: viewport)
            .onScrollGeometryChange(for: ScrollMetrics.self) { geo in
                ScrollMetrics(offset: geo.contentOffset.y + geo.contentInsets.top, height: geo.contentSize.height)
            } action: { _, new in
                metrics = new
            }
            .mask(edgeFade)
            .overlay(alignment: .bottom) {
                if hiddenBelow > 0 {
                    Button {
                        if let lastID { withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(lastID, anchor: .bottom) } }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(hiddenBelow) more")
                            Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                        }
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.primary)
                        .padding(.horizontal, 9)
                        .frame(height: 20)
                        .background(Capsule().fill(Theme.pill))
                        .overlay(Capsule().strokeBorder(Theme.edge, lineWidth: 0.5))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Scroll to see the rest")
                    .offset(y: 10)
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: hiddenBelow > 0)
            .onChange(of: editingID) { _, id in
                if let id { withAnimation { proxy.scrollTo(id) } }
            }
        }
    }

    private var edgeFade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [hiddenAbove ? .clear : .black, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: 20)
            Color.black
            LinearGradient(colors: [.black, hiddenBelow > 0 ? .clear : .black], startPoint: .top, endPoint: .bottom)
                .frame(height: 36)
        }
    }
}

// MARK: - Top strip

private struct TopStrip: View {
    @EnvironmentObject private var store: TodoStore
    @EnvironmentObject private var state: PanelState
    @StateObject private var loginItem = LaunchAtLogin()
    @AppStorage(Theme.showTimesKey) private var showTimes = true
    @EnvironmentObject private var shortcut: GlobalShortcut

    private var shortcutLabel: String {
        guard let combo = shortcut.combo else { return "Open from Anywhere: Off" }
        if shortcut.registrationFailed { return "\(combo.display) is used by another app" }
        return "Open from Anywhere: \(combo.display)"
    }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                TabButton(symbol: "list.bullet", label: "To-dos", isActive: state.tab == .list) {
                    state.tab = .list
                }
                TabButton(symbol: "tray", label: "Archive", isActive: state.tab == .archive) {
                    store.endEditing()
                    state.tab = .archive
                }
            }
            Spacer()
            if shortcut.isRecording {
                Text("Press a new shortcut  ·  Esc to cancel")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .transition(.opacity)
                Spacer()
            }
            HStack(spacing: 6) {
                Button {
                    state.tab = .list
                    store.beginNew()
                } label: {
                    Image(systemName: "plus").font(.system(size: 14, weight: .semibold))
                }
                .buttonStyle(CircleIconButtonStyle())
                .help("New to-do (⌘N)")

                Menu {
                    Toggle("Show Times", isOn: $showTimes)
                    Toggle("Launch at Login", isOn: Binding(
                        get: { loginItem.isEnabled },
                        set: { loginItem.set($0) }
                    ))
                    Button("Clear Archive") { store.clearCompleted() }
                        .disabled(store.completedItems.isEmpty)
                    Divider()
                    Text(shortcutLabel)
                    Button("Change Shortcut…") { shortcut.isRecording = true }
                    if shortcut.combo != nil {
                        Button("Turn Off Shortcut") { shortcut.set(nil) }
                    } else {
                        Button("Turn On Shortcut (\(GlobalShortcut.defaultCombo.display))") {
                            shortcut.set(GlobalShortcut.defaultCombo)
                        }
                    }
                    Divider()
                    Button("Quit Menubar Todo") { NSApp.terminate(nil) }
                        .keyboardShortcut("q")
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(Theme.primary)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More")
                .onAppear { loginItem.refresh() }
            }
        }
        .frame(height: 28)
    }
}

private struct TabButton: View {
    let symbol: String
    let label: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isActive ? Theme.primary : Theme.secondary)
                .frame(width: 36, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isActive ? Theme.pill : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct CircleIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.primary)
            .frame(width: 26, height: 26)
            .background(Circle().fill(configuration.isPressed ? Theme.track : .clear))
            .contentShape(Circle())
    }
}

// MARK: - Today tile

private struct TodayTile: View {
    @EnvironmentObject private var store: TodoStore

    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return f
    }()

    var body: some View {
        let open = store.openCount
        let doneToday = store.completedToday().count
        let total = open + doneToday
        let fraction = total == 0 ? 0 : CGFloat(doneToday) / CGFloat(total)

        VStack(alignment: .leading, spacing: 0) {
            Text(Self.dateFormat.string(from: Date()).uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(0.66)
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
            Text("\(open)")
                .font(.system(size: 48, weight: .bold))
                .tracking(-1.4)
                .foregroundStyle(Theme.primary)
                .frame(height: 52)
                .contentTransition(.numericText())
            Text(open == 0 ? "all clear" : "left to do")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 0)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.primary).frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: 4)
        }
        .padding(14)
        .frame(width: 132, height: 132, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.tile))
    }
}

// MARK: - Rows

private struct TodoRow: View {
    @EnvironmentObject private var store: TodoStore
    @EnvironmentObject private var state: PanelState
    let todo: Todo
    var focusedID: FocusState<UUID?>.Binding
    @State private var hovering = false
    @State private var pickingDate = false
    @AppStorage(Theme.showTimesKey) private var showTimes = true

    private var isEditing: Bool { store.editingID == todo.id }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                let completing = !todo.isDone
                store.toggle(todo.id)
                if completing && state.tab == .list { state.linger(todo.id) }
            } label: {
                CheckCircle(isDone: todo.isDone, highlighted: isEditing)
            }
            .buttonStyle(.plain)
            .disabled(isEditing && todo.title.isEmpty)
            .help(todo.isDone ? "Mark as not done" : "Mark as done")

            title

            meta

            trailing.frame(width: 16, height: 16)
        }
        .padding(.horizontal, 8)
        .frame(height: Theme.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(rowFill)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onChange(of: pickingDate) { _, open in
            // Picking a date shouldn't knock you out of the row you're typing in.
            if !open, isEditing {
                DispatchQueue.main.async { focusedID.wrappedValue = todo.id }
            }
        }
    }

    // MARK: Timing

    /// Right-hand timing: due date or creation time for open to-dos, how long
    /// it took (or on time / late, if it had a due date) for done ones.
    @ViewBuilder
    private var meta: some View {
        if todo.isDone {
            if let late = todo.daysLate() {
                Text(late <= 0 ? "on time" : "\(late)d late")
                    .font(Theme.metaFont)
                    .foregroundStyle(late <= 0 ? Theme.accent : Theme.late)
            } else if let took = todo.timeToComplete {
                Text("took \(TodoFormat.duration(took))")
                    .font(Theme.metaFont)
                    .foregroundStyle(Theme.secondary)
            }
        } else {
            HStack(spacing: 8) {
                if todo.dueDate == nil, showTimes, !isEditing, !todo.title.isEmpty {
                    Text(TodoFormat.created(todo.createdAt))
                        .font(Theme.metaFont)
                        .foregroundStyle(Theme.tertiary)
                }
                if todo.dueDate != nil || isEditing || hovering || pickingDate {
                    dueButton
                }
            }
        }
    }

    private var dueButton: some View {
        Button { pickingDate.toggle() } label: {
            HStack(spacing: 4) {
                Image(systemName: "calendar")
                    .font(.system(size: 10, weight: .semibold))
                if let due = todo.dueDate {
                    Text(TodoFormat.day(due)).font(Theme.metaFont)
                }
            }
            .foregroundStyle(dueColor)
            .padding(.horizontal, todo.dueDate == nil ? 2 : 6)
            .frame(height: 18)
            .background(
                Capsule().fill(todo.dueDate == nil ? Color.clear : Theme.pill)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(todo.dueDate == nil ? "Add a due date" : "Change due date")
        .popover(isPresented: $pickingDate, arrowEdge: .bottom) {
            DuePicker(current: todo.dueDate) { date in
                store.setDueDate(date, for: todo.id)
                pickingDate = false
            }
        }
    }

    private var dueColor: Color {
        guard let due = todo.dueDate else { return Theme.secondary }
        if todo.isOverdue() { return Theme.late }
        if Calendar.current.isDateInToday(due) { return Theme.accent }
        return Theme.primary
    }

    private var rowFill: Color {
        if isEditing { return Theme.focusWash }
        return hovering ? Theme.tile : .clear
    }

    @ViewBuilder
    private var title: some View {
        if isEditing {
            ZStack(alignment: .leading) {
                if store.title(for: todo.id).isEmpty {
                    Text("New to-do")
                        .font(Theme.rowFont)
                        .foregroundStyle(Theme.placeholder)
                        .allowsHitTesting(false)
                }
                TextField("", text: Binding(
                    get: { store.title(for: todo.id) },
                    set: { store.setTitle($0, for: todo.id) }
                ))
                .textFieldStyle(.plain)
                .font(Theme.rowFont)
                .foregroundStyle(Theme.primary)
                .focused(focusedID, equals: todo.id)
                .onSubmit { store.commit(todo.id) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(todo.title)
                .font(todo.isDone ? Theme.rowDoneFont : Theme.rowFont)
                .strikethrough(todo.isDone, color: Theme.tertiary)
                .foregroundStyle(todo.isDone ? Theme.tertiary : Theme.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    if !todo.isDone { store.editingID = todo.id }
                }
                .help(todo.title + "\n" + TodoFormat.details(for: todo))
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if hovering && !isEditing {
            Button { store.delete(todo.id) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Delete")
        } else {
            Color.clear
        }
    }
}

private struct CheckCircle: View {
    let isDone: Bool
    let highlighted: Bool

    var body: some View {
        ZStack {
            if isDone {
                Circle().fill(Theme.accent)
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
            } else {
                Circle().strokeBorder(highlighted ? Theme.accent : Theme.ring, lineWidth: 1.5)
            }
        }
        .frame(width: 16, height: 16)
        .contentShape(Circle())
    }
}

// MARK: - Due date picker

private struct DuePicker: View {
    let current: Date?
    let onPick: (Date?) -> Void
    @State private var selection: Date

    init(current: Date?, onPick: @escaping (Date?) -> Void) {
        self.current = current
        self.onPick = onPick
        _selection = State(initialValue: current ?? Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Due date")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondary)
            HStack(spacing: 6) {
                quick("Today", days: 0)
                quick("Tomorrow", days: 1)
                quick("Next Week", days: 7)
            }
            DatePicker("", selection: $selection, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(Theme.accent)
                .onChange(of: selection) { _, date in onPick(date) }
            if current != nil {
                Button("Remove due date") { onPick(nil) }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.late)
            }
        }
        .padding(12)
        .environment(\.colorScheme, .dark)
    }

    private func quick(_ label: String, days: Int) -> some View {
        Button {
            let day = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
            onPick(day)
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.primary)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule().fill(Theme.pill))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Empty state

private struct EmptyStateView: View {
    let tab: PanelState.Tab

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: tab == .list ? "checkmark.square" : "tray")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(Theme.secondary)
                .padding(.bottom, 6)
            Text(tab == .list ? "Nothing to do" : "Nothing archived yet")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.primary)
            Text(tab == .list ? "Press + or ⌘N to add one." : "Done to-dos move here automatically.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 132)
    }
}
