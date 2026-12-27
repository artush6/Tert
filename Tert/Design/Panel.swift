import AppKit

/// A solid panel with rounded corners and a thin edge.
/// Used for the settings groups and `MenuPanel`. Single controls float on `Floating` instead.
class Panel: NSView {
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }
    var radius = Shape.panelCorner { didSet { needsDisplay = true } }
    var fill = NSColor.canvas { didSet { needsDisplay = true } }
    var outline = NSColor.outline { didSet { needsDisplay = true } }
    /// A soft shadow, for panels that open over the pages.
    var isRaised = false { didSet { needsDisplay = true } }
    /// Holds the panel's content and clips it to the rounded shape.
    let content = Surface()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        content.clipsToBounds = true
        addSubview(content)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        content.frame = bounds
    }

    override func updateLayer() {
        guard let layer else { return }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let dark = effectiveAppearance.isDark
            layer.backgroundColor = fill.cgColor
            layer.borderColor = outline.cgColor
            layer.shadowColor = NSColor.black.cgColor
            layer.shadowOpacity = isRaised ? (dark ? 0.4 : 0.13) : 0
            layer.shadowRadius = 20
            layer.shadowOffset = CGSize(width: 0, height: -8)
        }
        layer.borderWidth = 1
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        content.radius = radius
    }
}
