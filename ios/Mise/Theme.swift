import SwiftUI
import UIKit

/// The site's palette (the `:root` variables in
/// `app/assets/stylesheets/application.css`), light and dark. Compiled into
/// the app and the share extension alike.
enum Theme {
    /// `--color-cream`: the page.
    static let background = dynamic(light: 0xfdfbf7, dark: 0x1a1916)
    /// `--color-warm-white`: the cards and rows that sit on it.
    static let surface = dynamic(light: 0xfffef9, dark: 0x262420)
    /// `--color-primary`: terracotta.
    static let accent = Color(uiColor: accentUI)
    /// `--color-secondary`: the herb green, for done and good.
    static let herb = dynamic(light: 0x4a6741, dark: 0x7a9970)
    /// `--color-text-muted`.
    static let muted = dynamic(light: 0x6b6560, dark: 0xa8a299)
    /// `--color-border`.
    static let border = dynamic(light: 0xe0dbd3, dark: 0x3a3632)

    /// `--dish-1` to `--dish-6`: a colour a dish when several are cooked at
    /// once, so its timer and its steps can be told at a glance.
    static func dish(_ index: Int) -> Color { dishes[index % dishes.count] }
    private static let dishes = [
        dynamic(light: 0xbf5433, dark: 0xd4714f), dynamic(light: 0x4a6741, dark: 0x7a9970), dynamic(light: 0xb07d12, dark: 0xd4a03a),
        dynamic(light: 0x7a4a7a, dark: 0xb07fb0), dynamic(light: 0x2f7a7a, dark: 0x5fb0b0), dynamic(light: 0x4a5f8a, dark: 0x8098c8),
    ]

    static let accentUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0xd4714f) : rgb(0xbf5433) }
    /// An empty checkbox: `--color-border` is too faint to find one by.
    static let unchecked = muted.opacity(0.7)

    static func ui(_ color: Color) -> UIColor { UIColor(color) }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) })
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }
}

extension View {
    /// A list on the kitchen's cream instead of the system's grey.
    func kitchen() -> some View {
        scrollContentBackground(.hidden).background(Theme.background)
    }
}
