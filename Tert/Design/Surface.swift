import AppKit

/// A flipped view that fills itself with a color and optional rounded corners.
/// Most of Tert's layout is done by hand in flipped coordinates, top-left origin.
class Surface: NSView {
    override var isFlipped: Bool { true }
    var fill = NSColor.clear { didSet { needsDisplay = true } }
    var radius: CGFloat = 0 { didSet { needsDisplay = true } }
    /// A hairline along the bottom edge.
    var edge = false
    /// A hairline around the shape.
    var border: NSColor? { didSet { needsDisplay = true } }
    var borderWidth: CGFloat = 1 { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        fill.setFill()
        shape.fill()
        if let border {
            border.setStroke()
            let half = borderWidth / 2
            let line = NSBezierPath(roundedRect: bounds.insetBy(dx: half, dy: half), xRadius: max(0, radius - half), yRadius: max(0, radius - half))
            line.lineWidth = borderWidth
            line.stroke()
        }
        if edge {
            NSColor.separatorColor.setFill()
            NSRect(x: 0, y: bounds.maxY - 0.5, width: bounds.width, height: 0.5).fill()
        }
    }
}
