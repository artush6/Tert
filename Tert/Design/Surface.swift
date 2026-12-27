import AppKit

/// A flipped view that fills itself with a color and optional rounded corners.
/// Most of Tert's layout is done by hand in flipped coordinates, top-left origin.
class Surface: NSView {
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }
    var fill = NSColor.clear { didSet { needsDisplay = true } }
    var radius: CGFloat = 0 { didSet { if radius != oldValue { needsDisplay = true } } }
    /// A line around the shape.
    var border: NSColor? { didSet { needsDisplay = true } }
    private var isFading = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Changes the fill the way every control does under the pointer.
    func fade(to color: NSColor, border edge: NSColor? = nil) {
        isFading = true
        fill = color
        border = edge
    }

    override func updateLayer() {
        Shape.paint(self, fill: fill, edge: border, radius: radius, fading: isFading)
        isFading = false
    }
}
