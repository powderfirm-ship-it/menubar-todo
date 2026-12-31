import AppKit
import TodoCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let env = ProcessInfo.processInfo.environment
    /// MENUBAR_TODO_DATA points at another JSON file (used for testing).
    private lazy var store = TodoStore(
        fileURL: env["MENUBAR_TODO_DATA"].map { URL(fileURLWithPath: $0) } ?? TodoStore.defaultFileURL
    )
    private var statusItem: NSStatusItem!
    private var panelController: PanelController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `make screenshots`: render the README images, then quit.
        if let dir = env["MENUBAR_TODO_SNAPSHOTS"] {
            Snapshots.run(into: URL(fileURLWithPath: dir))
            NSApp.terminate(nil)
            return
        }

        installMainMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
            let image = NSImage(systemSymbolName: "checkmark.square", accessibilityDescription: "Menubar Todo")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "Menubar Todo"
        }

        panelController = PanelController(store: store, statusItem: statusItem)

        // MENUBAR_TODO_OPEN=1 opens the panel at launch (used for testing).
        if env["MENUBAR_TODO_OPEN"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.panelController.show() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.endEditing()
    }

    @objc private func statusItemClicked(_ sender: Any?) {
        panelController.toggle()
    }

    /// The menu is never shown (the app has no menu bar of its own), but its
    /// key equivalents are what make ⌘C / ⌘V / ⌘A / ⌘Z work in text fields.
    private func installMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Menubar Todo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)

        NSApp.mainMenu = main
    }
}
