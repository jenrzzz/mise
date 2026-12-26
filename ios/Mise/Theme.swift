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

    static let accentUI = rgb(0xc75d3a)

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
