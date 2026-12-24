import AppKit

/// Tert's monochrome palette. Every color resolves to a light and a dark value, so views
/// pick up the system appearance on their own. Keep new colors here instead of inline.
extension NSColor {
    /// An opaque gray with one value per appearance.
    static func gray(_ light: CGFloat, _ dark: CGFloat) -> NSColor {
        NSColor(name: nil) { $0.isDark ? NSColor(white: dark, alpha: 1) : NSColor(white: light, alpha: 1) }
    }
    /// The ink color at an opacity: black on light, white on dark.
    static func ink(_ light: CGFloat, _ dark: CGFloat) -> NSColor {
        NSColor(name: nil) { $0.isDark ? NSColor(white: 1, alpha: dark) : NSColor(white: 0, alpha: light) }
    }

    /// Behind the pages.
    static let canvas = gray(0.925, 0.105)
    /// The welcome screen.
    static let paper = gray(0.978, 0.13)
    /// Floating panels such as the thumbnail sidebar: a step above the canvas.
    static let panel = gray(0.985, 0.155)
    /// Text, symbols and the primary button.
    static let ink = gray(0.105, 0.95)
    /// Thin borders on panels and cards.
    static let hairline = ink(0.08, 0.1)
    /// Hover, selection and press fills for controls.
    static let hoverFill = ink(0.055, 0.08)
    static let selectedFill = ink(0.085, 0.13)
    static let pressedFill = ink(0.13, 0.18)
    /// Where a dragged file will land. Mid grays, because they must show on white pages
    /// and on the dark canvas at the same time.
    static let dropFill = NSColor(white: 0.5, alpha: 0.22)
    static let dropEdge = NSColor(white: 0.5, alpha: 0.75)
}

extension NSAppearance {
    var isDark: Bool { bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
}
