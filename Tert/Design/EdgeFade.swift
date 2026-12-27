import AppKit

/// The background of the header: solid behind the controls, then dissolving over a few points,
/// so pages fade out as they scroll under it instead of being cut off. It never takes clicks.
final class EdgeFade: NSView {
    /// How far the fade reaches below the header.
    static let reach: CGFloat = 12
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }
    private let gradient = CAGradientLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(gradient)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        let solid = max(0, bounds.height - Self.reach) / max(1, bounds.height)
        gradient.locations = [0, NSNumber(value: Double(solid)), 1]
        CATransaction.commit()
    }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = NSColor.canvas
            gradient.colors = [color.cgColor, color.cgColor, color.withAlphaComponent(0).cgColor]
        }
        // A flipped view's layer starts at the top edge, so the fade runs from 0 to 1.
        gradient.startPoint = CGPoint(x: 0.5, y: isFlipped ? 0 : 1)
        gradient.endPoint = CGPoint(x: 0.5, y: isFlipped ? 1 : 0)
    }
}
