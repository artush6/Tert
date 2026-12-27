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

    /// The one background of the reader: behind the pages, the header and the side bar.
    static let canvas = gray(1, 0.105)
    /// Shapes that float over the pages, such as the page control and menus. In the dark
    /// they are a step lighter, because a shadow doesn't show there.
    static let floating = gray(1, 0.165)
    /// The edge of a floating shape.
    static let outline = ink(0.11, 0.14)
    /// Lines between the side bar, the panes and the sections of a menu.
    static let divider = ink(0.08, 0.1)
    /// The edge of a page, which would otherwise disappear on the white canvas.
    static let pageEdge = NSColor(white: 0.5, alpha: 0.32)
    /// Text and symbols.
    static let ink = gray(0.105, 0.95)
    /// Hover, selection and press fills for controls.
    static let hoverFill = ink(0.028, 0.05)
    static let selectedFill = ink(0.042, 0.085)
    static let pressedFill = ink(0.075, 0.13)
    /// The faint line around whatever is selected. It carries the shape, so the fill can stay light.
    static let selectedEdge = ink(0.055, 0.07)
    /// The selected tab, and any other tab under the pointer. Opaque, because the close
    /// button uses them to cover the end of the title.
    static let tabFill = gray(0.958, 0.18)
    static let tabHover = gray(0.972, 0.15)
    /// The marks at the edge of the pages for everything but the current one.
    static let quietMark = gray(0.79, 0.36)
    /// The bookmark on a pinned document. The only color in the app that isn't a gray.
    static let bookmark = NSColor(srgbRed: 0.84, green: 0.24, blue: 0.19, alpha: 1)
    /// Where a dragged file will land. Mid grays, because they must show on white pages
    /// and on the dark canvas at the same time.
    static let dropFill = NSColor(white: 0.5, alpha: 0.22)
    static let dropEdge = NSColor(white: 0.5, alpha: 0.75)

    /// The opaque result of laying a see-through color over another.
    func composited(over base: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            var result = base
            appearance.performAsCurrentDrawingAppearance {
                guard let top = self.usingColorSpace(.sRGB), let below = base.usingColorSpace(.sRGB) else { return }
                result = below.blended(withFraction: top.alphaComponent, of: top.withAlphaComponent(1)) ?? base
            }
            return result
        }
    }
}

extension NSAppearance {
    var isDark: Bool { bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
}
