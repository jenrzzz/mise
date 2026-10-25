import UIKit

/// Colours mirroring the web app's palette (the `:root` variables in
/// `app/assets/stylesheets/application.css`), light and dark, so native chrome —
/// the window behind the status bar, the tab bar, the share card — sits flush
/// against the page.
///
/// Compiled into both targets (the `Shared` source folder in `project.yml`).
enum ShellTheme {
    /// `--color-cream`: the page background.
    static let background = dynamic(light: 0xfdfbf7, dark: 0x1a1916)
    /// `--color-warm-white`: the bars and cards that sit on it.
    static let surface = dynamic(light: 0xfffef9, dark: 0x0f0e0c)
    /// `--color-primary`: terracotta.
    static let accent = rgb(0xc75d3a)
    /// `--color-secondary`: the herb green, for success.
    static let herb = rgb(0x4a6741)
    /// `--color-text`.
    static let text = dynamic(light: 0x2d2a26, dark: 0xf0ebe4)
    /// `--color-text-muted`.
    static let muted = dynamic(light: 0x6b6560, dark: 0xa8a299)
    /// `--color-border`.
    static let border = dynamic(light: 0xe0dbd3, dark: 0x3a3632)

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) }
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
