import AppKit

/// A floating Liquid Glass shape for controls: the header groups, the page and zoom pill,
/// the find field and the zoom badge. macOS 26 and later use `NSGlassEffectView`; earlier
/// systems get a blurred material with a hairline edge. Put controls in `content`.
final class Glass: NSView {
    override var isFlipped: Bool { true }
    /// Flipped container for the controls on the glass.
    let content = Surface()
    /// Corner radius. `nil` makes a capsule (half the height).
    var cornerRadius: CGFloat? { didSet { needsLayout = true } }
    private let effect: NSView

    override init(frame: NSRect) {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.contentView = content
            effect = glass
        } else {
            let blur = NSVisualEffectView()
            blur.material = .popover
            blur.blendingMode = .withinWindow
            blur.state = .active
            blur.wantsLayer = true
            blur.layer?.masksToBounds = true
            blur.layer?.borderWidth = 0.5
            blur.addSubview(content)
            effect = blur
        }
        super.init(frame: frame)
        addSubview(effect)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        effect.frame = bounds
        content.frame = bounds
        let radius = cornerRadius ?? bounds.height / 2
        if #available(macOS 26.0, *), let glass = effect as? NSGlassEffectView {
            glass.cornerRadius = radius
        } else {
            effect.layer?.cornerRadius = radius
            effect.layer?.cornerCurve = .continuous
            effectiveAppearance.performAsCurrentDrawingAppearance {
                effect.layer?.borderColor = NSColor.hairline.cgColor
            }
        }
    }
}
