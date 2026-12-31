import AppKit
import Combine
import SwiftUI
import TodoCore

/// Shared UI state the controller and the SwiftUI view both touch.
@MainActor
final class PanelState: ObservableObject {
    enum Tab { case list, archive }
    @Published var tab: Tab = .list
    /// The row being dragged to a new position, if any.
    var dragging: UUID?

    /// Just-checked to-dos stay visible in the list for a moment (so the
    /// check registers), then archive themselves.
    @Published private(set) var lingering: Set<UUID> = []

    func linger(_ id: UUID) {
        lingering.insert(id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in
            self?.lingering.remove(id)
        }
    }
}

/// Borderless, transparent panel so the SwiftUI content can draw the black
/// rounded slab itself. Non-activating, like Spotlight: it takes keyboard
/// focus without pulling the user's current app out of the foreground.
final class TodoPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Theme.panelWidth, height: 220),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        isFloatingPanel = true
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        appearance = NSAppearance(named: .darkAqua)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PanelController: NSObject {
    private let store: TodoStore
    private let state = PanelState()
    private var shortcut: GlobalShortcut!
    private let panel = TodoPanel()
    private let hostingView: NSHostingView<AnyView>
    private weak var statusItem: NSStatusItem?
    private var clickMonitor: Any?
    private var keyMonitor: Any?
    private var contentSize = CGSize(width: Theme.panelWidth, height: 220)
    private var subscriptions = Set<AnyCancellable>()
    private var lastClosed = Date.distantPast

    init(store: TodoStore, statusItem: NSStatusItem) {
        self.store = store
        self.statusItem = statusItem
        hostingView = NSHostingView(rootView: AnyView(EmptyView()))
        super.init()

        shortcut = GlobalShortcut(onPress: { [weak self] in self?.toggle() })

        let root = PanelView()
            .environmentObject(store)
            .environmentObject(state)
            .environmentObject(shortcut)
        hostingView.rootView = AnyView(root)
        // Report the SwiftUI content's size as intrinsicContentSize so we can
        // measure it; the panel frame itself is set by `place()`.
        hostingView.sizingOptions = [.intrinsicContentSize]
        panel.contentView = hostingView

        // Re-measure after anything that can change the panel's height.
        store.objectWillChange
            .merge(with: state.objectWillChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refit() }
            .store(in: &subscriptions)

        // Switching to another app (Cmd-Tab, clicking a Dock icon) closes the panel.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    var isShown: Bool { panel.isVisible }

    func toggle() {
        if isShown {
            close()
        } else if Date().timeIntervalSince(lastClosed) > 0.35 {
            show()
        }
        // else: pressing the icon already closed the panel (the app loses
        // focus on mouse-down), so this click was meant as "close".
    }

    func show() {
        state.tab = .list
        measure()
        place()
        // Bring the app forward (as MenuBarExtra does) so the panel gets the keyboard.
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { self.statusItem?.button?.highlight(true) }
        startMonitors()
        writeDebugState()
    }

    func close() {
        guard panel.isVisible else { return }
        store.endEditing()
        state.dragging = nil
        shortcut.isRecording = false
        panel.orderOut(nil)
        lastClosed = Date()
        statusItem?.button?.highlight(false)
        stopMonitors()
        // Hand the keyboard back to whatever app was in front before.
        if NSApp.isActive { NSApp.hide(nil) }
        writeDebugState()
    }

    /// MENUBAR_TODO_DEBUG_STATE=<file>: writes "key" while the panel has the
    /// keyboard, else "idle". Lets UI tests confirm focus before typing.
    private func writeDebugState() {
        guard let path = ProcessInfo.processInfo.environment["MENUBAR_TODO_DEBUG_STATE"] else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let s = (self.panel.isVisible && self.panel.isKeyWindow && NSApp.isActive) ? "key" : "idle"
            try? s.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    // MARK: Layout

    private func measure() {
        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.intrinsicContentSize
        if size.width > 0, size.height > 0 { contentSize = size }
    }

    /// Called after a change has rendered: grow or shrink to fit, top fixed.
    private func refit() {
        guard panel.isVisible else { return }
        let old = contentSize
        measure()
        if contentSize != old { place() }
    }

    /// Centers the panel under the status item, keeps it on screen, and keeps
    /// its top edge fixed just below the menu bar as the list grows.
    private func place() {
        guard let button = statusItem?.button, let buttonWindow = button.window else { return }
        let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let visible = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame ?? .zero

        var x = buttonRect.midX - contentSize.width / 2
        x = min(max(x, visible.minX + 8), visible.maxX - contentSize.width - 8)
        let top = buttonRect.minY - 6

        panel.setFrame(
            NSRect(x: x.rounded(), y: (top - contentSize.height).rounded(),
                   width: contentSize.width, height: contentSize.height),
            display: true
        )
        panel.invalidateShadow()
    }

    // MARK: Events

    private func startMonitors() {
        stopMonitors()
        // Any click in another app closes the panel (clicks on our own status
        // item are local events and go through `toggle` instead).
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let chars = event.charactersIgnoringModifiers
            let handled = MainActor.assumeIsolated {
                self?.handleKey(keyCode: keyCode, mods: mods, chars: chars) ?? false
            }
            return handled ? nil : event
        }
    }

    private func stopMonitors() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        clickMonitor = nil
        keyMonitor = nil
    }

    /// Returns true when the key was handled and should be swallowed.
    private func handleKey(keyCode: UInt16, mods: NSEvent.ModifierFlags, chars: String?) -> Bool {
        guard panel.isKeyWindow else { return false }
        if shortcut.isRecording {
            return shortcut.record(keyCode: keyCode, modifiers: mods, characters: chars)
        }
        let key = chars?.lowercased()
        if keyCode == 53 {  // Esc: leave the row, or close if not editing
            if store.editingID != nil { store.endEditing() } else { close() }
            return true
        }
        if mods == .command, key == "n" {
            newTodo()
            return true
        }
        // ⌥⌘↑ / ⌥⌘↓ move the row you're typing in.
        let chord = mods.intersection([.command, .option, .shift, .control])
        if chord == [.command, .option], keyCode == 126 || keyCode == 125, let id = store.editingID {
            store.moveStep(id, by: keyCode == 126 ? -1 : 1)
            return true
        }
        if mods == .command, key == "w" {
            close()
            return true
        }
        return false
    }

    private func newTodo() {
        state.tab = .list
        store.beginNew()
    }
}
