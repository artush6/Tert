import AppKit

/// Tert's mark: a page split into two tall panes, like the reader's split view.
/// Drawn in a 100 × 100 box (y up) in one solid color; callers scale it.
/// Used by `Mark` on the welcome screen and by `Tools/Icon.swift` to render the app icon.
func drawEmblem(color: NSColor) {
    let width: CGFloat = 46, gap: CGFloat = 8, radius: CGFloat = 6.5
    color.setFill()
    NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: width, height: 100), xRadius: radius, yRadius: radius).fill()
    NSBezierPath(roundedRect: NSRect(x: width + gap, y: 0, width: width, height: 100), xRadius: radius, yRadius: radius).fill()
}
