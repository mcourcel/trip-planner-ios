import SwiftUI
import UIKit

// Ocean blue and sunset coral on warm sand: a travel feel, with text contrast of at least 4.5 to 1.

private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

private func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}

enum Palette {
    static let primary = dynamic(0x0B5D7A, 0x8DD0EA)
    static let onPrimary = dynamic(0xFFFFFF, 0x003546)
    static let primaryContainer = dynamic(0xC6E9F5, 0x004D64)
    static let onPrimaryContainer = dynamic(0x002634, 0xC6E9F5)
    static let secondary = dynamic(0xB4501B, 0xFFB68F)
    static let onSecondary = dynamic(0xFFFFFF, 0x572000)
    static let tertiary = dynamic(0x2E6B3F, 0x9CD4A8)
    static let background = dynamic(0xFBF8F3, 0x15140F)
    static let card = dynamic(0xFFFFFF, 0x22201B)
    static let cardDone = dynamic(0xF6F1E9, 0x1E1C17)
    static let muted = dynamic(0x4A463F, 0xD0C8BB)
    static let track = dynamic(0xEDE6DA, 0x4A463F)

    private static let badges: [(UInt32, UInt32, UInt32, UInt32)] = [
        // light background, light text, dark background, dark text
        (0xC6E9F5, 0x002634, 0x004D64, 0xC6E9F5),
        (0xFFDCC8, 0x3A1300, 0x7A3207, 0xFFDCC8),
        (0xB8F0C3, 0x00210B, 0x145229, 0xB8F0C3),
        (0xEBDCFF, 0x26074A, 0x5B3A78, 0xEBDCFF),
        (0xFFE08A, 0x231B00, 0x6B5300, 0xFFE08A),
        (0xFFD9DF, 0x3F0012, 0x7A2638, 0xFFD9DF),
    ]

    /// A colour pair for each category's badge.
    static func badge(_ name: String) -> (Color, Color) {
        var i = Suggestions.order.firstIndex(of: name) ?? -1
        if i < 0 { i = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } }
        let p = badges[i % badges.count]
        return (dynamic(p.0, p.2), dynamic(p.1, p.3))
    }
}
