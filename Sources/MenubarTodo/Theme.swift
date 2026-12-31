import SwiftUI

/// Values from the approved v2 design (design/BRIEF.md, "v2: black widget style").
enum Theme {
    static let panelWidth: CGFloat = 560
    static let panelRadius: CGFloat = 22
    static let rowHeight: CGFloat = 30
    static let rowSpacing: CGFloat = 2
    static let maxVisibleRows = 8

    static let panel = Color.black
    static let edge = Color.white.opacity(0.10)
    static let tile = Color(hex: 0x1C1C1E)
    static let pill = Color(hex: 0x2C2C2E)
    static let track = Color(hex: 0x3A3A3C)
    static let ring = Color(hex: 0x545458)
    static let primary = Color.white
    static let secondary = Color(hex: 0x8E8E93)
    static let tertiary = Color(hex: 0x636366)
    static let accent = Color(hex: 0x5BBF8F)
    static let onAccent = Color(hex: 0x0E2A1F)
    static let focusWash = Color(hex: 0x0F2E22)
    static let placeholder = Color(hex: 0x5E8F78)
    static let late = Color(hex: 0xFF6961)

    static let metaFont = Font.system(size: 11, weight: .medium).monospacedDigit()

    /// UserDefaults key for "Show Times" in the ••• menu.
    static let showTimesKey = "showTimes"

    static let rowFont = Font.system(size: 13, weight: .semibold)
    static let rowDoneFont = Font.system(size: 13, weight: .medium)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
