import AppKit

/// A solid floating panel: continuous rounded corners, a hairline edge and a soft shadow.
/// Used for content surfaces (the thumbnail sidebar). Controls float on `Glass` instead.
class Panel: NSView {
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }
    var radius: CGFloat = 14 { didSet { needsDisplay = true } }
    /// Holds the panel's content and clips it to the rounded shape.
    let content = Surface()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        content.wantsLayer = true
        content.layer?.masksToBounds = true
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
            layer.backgroundColor = NSColor.panel.cgColor
            layer.borderColor = NSColor.hairline.cgColor
            layer.shadowColor = NSColor.black.cgColor
            layer.shadowOpacity = dark ? 0.4 : 0.09
            layer.shadowRadius = 10
            layer.shadowOffset = CGSize(width: 0, height: -2)
        }
        layer.borderWidth = 1
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        content.layer?.cornerRadius = radius
        content.layer?.cornerCurve = .continuous
    }
}
