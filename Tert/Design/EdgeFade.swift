import AppKit

/// The soft fade under the floating header: the canvas color dissolving into the pages,
/// so text scrolling under the glass controls stays quiet. It never takes clicks.
final class EdgeFade: NSView {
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
        CATransaction.commit()
    }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = NSColor.canvas
            gradient.colors = [color.withAlphaComponent(0.88).cgColor, color.withAlphaComponent(0.5).cgColor,
                               color.withAlphaComponent(0).cgColor]
        }
        gradient.locations = [0, 0.5, 1]
        // Layers are not flipped: start at the top edge (y = 1) and fade downward.
        gradient.startPoint = CGPoint(x: 0.5, y: isFlipped ? 0 : 1)
        gradient.endPoint = CGPoint(x: 0.5, y: isFlipped ? 1 : 0)
    }
}
