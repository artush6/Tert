import AppKit

/// A flat shape that floats over the pages: a solid fill, a thin outline and a soft shadow.
/// Used by the page control, the find field, the zoom badge and the pane buttons.
/// Put controls in `content`.
final class Floating: NSView {
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }
    /// Flipped container for the controls on the shape.
    let content = Surface()
    /// Corner radius. `nil` makes a capsule (half the height).
    var cornerRadius: CGFloat? { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        addSubview(content)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        content.frame = bounds
        needsDisplay = true
    }

    override func updateLayer() {
        guard let layer else { return }
        layer.cornerRadius = cornerRadius ?? bounds.height / 2
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer.backgroundColor = NSColor.floating.cgColor
            layer.borderColor = NSColor.outline.cgColor
            layer.shadowColor = NSColor.black.cgColor
        }
        layer.shadowOpacity = effectiveAppearance.isDark ? 0.4 : 0.09
        layer.shadowRadius = 7
        layer.shadowOffset = CGSize(width: 0, height: -3)
    }
}
