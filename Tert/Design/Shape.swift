import AppKit

/// The one shape of Tert's controls and how it is colored. Buttons, tabs, menu rows and list
/// rows all go through here, so they have the same corners and fade at the same speed.
enum Shape {
    /// Controls up to 34 points tall are capsules. Taller ones keep the same round corners.
    static let cornerLimit: CGFloat = 17
    /// Space between a panel's edge and the controls inside.
    static let panelPadding: CGFloat = 7
    /// Corners of a panel that run parallel to the controls inside.
    static let panelCorner = cornerLimit + panelPadding

    static func radius(for size: NSSize) -> CGFloat { min(cornerLimit, min(size.width, size.height) / 2) }

    /// Colors a view's layer. With `fading` it starts from what is on screen right now.
    static func paint(_ view: NSView, fill: NSColor, edge: NSColor?, edgeWidth: CGFloat = 1, radius: CGFloat, fading: Bool) {
        guard let layer = view.layer else { return }
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            let clear = NSColor.clear.cgColor
            let colors = [("backgroundColor", fill.cgColor), ("borderColor", edge?.cgColor ?? clear)]
            for (key, color) in colors {
                let shown = (layer.presentation() ?? layer).value(forKey: key) ?? clear
                layer.setValue(color, forKey: key)
                if fading { Motion.animate(layer, key, from: shown, to: color, duration: Motion.hover) }
            }
        }
        layer.borderWidth = edge == nil ? 0 : edgeWidth
        layer.cornerRadius = radius
        // Continuous corners flatten the round ends of a capsule.
        let isCapsule = radius >= min(view.bounds.width, view.bounds.height) / 2 - 0.5
        layer.cornerCurve = isCapsule ? .circular : .continuous
    }
}
