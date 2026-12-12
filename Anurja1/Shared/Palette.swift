import SwiftUI
#if os(iOS)
import UIKit
#endif

extension Color {
    init(hex: UInt32) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue)
    }

    /// A colour with a light and a dark variant. watchOS is always dark.
    init(light: UInt32, dark: UInt32) {
        #if os(iOS)
        self.init(
            uiColor: UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(
                    red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
            })
        #else
        self.init(hex: dark)
        #endif
    }

    #if os(iOS)
    // The iPhone and iPad app use the system's own grouped colours, so every
    // screen looks and adapts (dark mode, contrast) like a built-in app.
    static let cream = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    #else
    static let cream = Color(light: 0xFAF3EB, dark: 0x17130F)
    static let card = Color(light: 0xFFFFFF, dark: 0x251E1A)
    #endif
    static let terracotta = Color(hex: 0xAA5A43)
    static let terracottaText = Color(light: 0xAA5A43, dark: 0xE39478)
    static let maroon = Color(light: 0x7A1F2B, dark: 0xE8949E)
    static let forest = Color(light: 0x3B5B4B, dark: 0x9CC7AE)
    static let sage = Color(light: 0x5E7466, dark: 0x8FA597)
    #if os(iOS)
    static let sand = Color(uiColor: .separator)
    static let blush = Color(light: 0xF6E0D7, dark: 0x4A2E25)
    static let ink = Color(uiColor: .label)
    static let muted = Color(uiColor: .secondaryLabel)
    #else
    static let sand = Color(light: 0xEEE2D6, dark: 0x3A2F28)
    static let blush = Color(light: 0xE0BBA8, dark: 0x5C3B30)
    static let ink = Color(light: 0x2E241F, dark: 0xF4EBE3)
    static let muted = Color(light: 0x6F6157, dark: 0xB5A69A)
    #endif
    static let warmMid = Color(hex: 0xD9A68F)
    static let amber = Color(light: 0x9A6A00, dark: 0xF0C060)
    static let alert = Color(light: 0xA3262E, dark: 0xF08A8F)
}
