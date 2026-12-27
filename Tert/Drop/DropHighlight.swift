import AppKit

/// The rounded shape that marks where a dragged file will land. It is drawn by its layer,
/// so growing from the pointer to a full page stays smooth.
final class DropHighlight: NSView {
    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.borderWidth = 2
        layer?.cornerCurve = .continuous
    }
    required init?(coder: NSCoder) { fatalError() }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.dropFill.cgColor
            layer?.borderColor = NSColor.dropEdge.cgColor
        }
    }

    /// Changes the corners at the same pace as the frame animation.
    func round(to radius: CGFloat, animated: Bool) {
        guard let layer, layer.cornerRadius != radius else { return }
        let shown = layer.presentation()?.cornerRadius ?? layer.cornerRadius
        if animated { Motion.animate(layer, "cornerRadius", from: shown, to: radius, duration: Motion.move) }
        layer.cornerRadius = radius
    }
}
