import AppKit
import Carbon.HIToolbox

/// A system-wide hotkey via Carbon's RegisterEventHotKey. Works from any app
/// and needs no Accessibility permission.
final class HotKey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var onPress: (() -> Void)?

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { hotKey.onPress?() }
                return noErr
            },
            1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler
        )
    }

    deinit {
        unregister()
        if let handler { RemoveEventHandler(handler) }
    }

    /// Returns false if macOS refused (usually: another app already owns it).
    @discardableResult
    func register(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        unregister()
        var carbon: UInt32 = 0
        if modifiers.contains(.command) { carbon |= UInt32(cmdKey) }
        if modifiers.contains(.option) { carbon |= UInt32(optionKey) }
        if modifiers.contains(.control) { carbon |= UInt32(controlKey) }
        if modifiers.contains(.shift) { carbon |= UInt32(shiftKey) }
        let id = EventHotKeyID(signature: OSType(0x4D54_444F), id: 1)  // 'MTDO'
        let status = RegisterEventHotKey(UInt32(keyCode), carbon, id, GetApplicationEventTarget(), 0, &ref)
        if status != noErr { ref = nil }
        return status == noErr
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
    }
}

/// The user's "open the panel" shortcut: stored in UserDefaults, changeable
/// from the ••• menu (Change Shortcut… records the next key combo pressed).
@MainActor
final class GlobalShortcut: ObservableObject {
    struct Combo: Codable, Equatable {
        var keyCode: UInt16
        var modifiers: UInt
        var key: String

        var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

        /// "⌃⌥T", in the order macOS menus use.
        var display: String {
            var s = ""
            if flags.contains(.control) { s += "⌃" }
            if flags.contains(.option) { s += "⌥" }
            if flags.contains(.shift) { s += "⇧" }
            if flags.contains(.command) { s += "⌘" }
            return s + key
        }
    }

    static let defaultCombo = Combo(
        keyCode: UInt16(kVK_ANSI_T),
        modifiers: NSEvent.ModifierFlags([.control, .option]).rawValue,
        key: "T"
    )

    /// nil means the shortcut is turned off.
    @Published private(set) var combo: Combo?
    @Published private(set) var registrationFailed = false
    /// While true, the panel's next key combo becomes the shortcut.
    @Published var isRecording = false {
        didSet {
            guard isRecording != oldValue else { return }
            // The current hotkey would swallow its own keypress, so pause it.
            if isRecording { hotKey.unregister() } else { apply() }
        }
    }

    private let hotKey = HotKey()
    private let defaults = UserDefaults.standard
    private static let comboKey = "globalShortcut"
    private static let offKey = "globalShortcutOff"

    /// `register: false` builds it without claiming the hotkey (screenshots).
    init(register: Bool = true, onPress: @escaping () -> Void) {
        hotKey.onPress = onPress
        registers = register
        if defaults.bool(forKey: Self.offKey) {
            combo = nil
        } else if let data = defaults.data(forKey: Self.comboKey),
                  let saved = try? JSONDecoder().decode(Combo.self, from: data) {
            combo = saved
        } else {
            combo = Self.defaultCombo
        }
        apply()
    }

    func set(_ new: Combo?) {
        combo = new
        defaults.set(new == nil, forKey: Self.offKey)
        if let new, let data = try? JSONEncoder().encode(new) {
            defaults.set(data, forKey: Self.comboKey)
        }
        apply()
    }

    /// Handles a key press while recording. Returns true when it was used.
    func record(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?) -> Bool {
        let mods = modifiers.intersection([.command, .option, .control, .shift])
        if keyCode == UInt16(kVK_Escape), mods.isEmpty {
            isRecording = false
            return true
        }
        // Needs ⌘, ⌥ or ⌃ so it can't clash with plain typing.
        guard !mods.intersection([.command, .option, .control]).isEmpty,
              let name = Self.keyName(keyCode: keyCode, characters: characters)
        else {
            NSSound.beep()
            return true
        }
        set(Combo(keyCode: keyCode, modifiers: mods.rawValue, key: name))
        isRecording = false
        return true
    }

    private var registers = true

    private func apply() {
        guard !isRecording, registers else { return }
        hotKey.unregister()
        guard let combo else {
            registrationFailed = false
            return
        }
        registrationFailed = !hotKey.register(keyCode: combo.keyCode, modifiers: combo.flags)
        NSLog("MenubarTodo: shortcut \(combo.display) \(registrationFailed ? "could not be registered (in use?)" : "registered")")
    }

    static func keyName(keyCode: UInt16, characters: String?) -> String? {
        let named: [Int: String] = [
            kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
            kVK_ForwardDelete: "⌦", kVK_LeftArrow: "←", kVK_RightArrow: "→",
            kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖", kVK_End: "↘",
            kVK_PageUp: "⇞", kVK_PageDown: "⇟",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
            kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
            kVK_F11: "F11", kVK_F12: "F12",
        ]
        if let name = named[Int(keyCode)] { return name }
        guard let c = characters?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty,
              c.unicodeScalars.allSatisfy({ !($0.value >= 0xF700 && $0.value <= 0xF8FF) })
        else { return nil }
        return c.uppercased()
    }
}
