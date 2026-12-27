import AppKit

/// Shared timing for every animation in Tert. Pick the duration by what happens on screen,
/// never by feel: one curve and three durations keep the whole app moving the same way.
/// Every helper falls back to an instant change when Reduce Motion is on.
enum Motion {
    static var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// Starts quickly and settles softly, with no overshoot.
    static let curve = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
    /// A color or a small control fades in place: hover, press, selection.
    static let hover: TimeInterval = 0.14
    /// A shape opens, closes or slides to its neighbor: menus, page control, marks, tabs.
    static let open: TimeInterval = 0.22
    /// Large areas travel: side bar, header, a drop finding its place.
    static let move: TimeInterval = 0.32
    /// How long something that opened under the pointer waits before it closes again.
    /// Long enough to come back after overshooting the edge.
    static let patience: TimeInterval = 0.3

    /// Keep buttons anchored while their parent slides on or off screen.
    static func withoutAnimation(_ changes: () -> Void) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            context.allowsImplicitAnimation = false
            changes()
        }
    }

    /// Runs `changes` inside an animation group. Use `view.animator()` inside for frames and alpha.
    static func run(_ duration: TimeInterval, _ changes: () -> Void, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = reduced ? 0 : duration
            context.timingFunction = curve
            context.allowsImplicitAnimation = !reduced
            changes()
        }, completionHandler: completion)
    }

    /// Moves one property of a layer to a value that the caller has set already.
    static func animate(_ layer: CALayer, _ key: String, from start: Any?, to end: Any, duration: TimeInterval) {
        guard !reduced else { return }
        let animation = CABasicAnimation(keyPath: key)
        animation.fromValue = start
        animation.toValue = end
        animation.duration = duration
        animation.timingFunction = curve
        layer.add(animation, forKey: key)
    }

    /// Call just before changing what `view` shows. The old picture melts into the new one, so
    /// nothing pops in or out, whatever changes inside.
    static func crossfade(_ view: NSView, duration: TimeInterval = open) {
        guard !reduced, view.window != nil, let layer = view.layer else { return }
        let fade = CATransition()
        fade.type = .fade
        fade.duration = duration
        fade.timingFunction = curve
        layer.add(fade, forKey: "crossfade")
    }
}

extension NSView {
    /// How much smaller something is when it starts to open.
    private static let closedScale: CGFloat = 0.96

    /// Fades in place.
    func transition(to alpha: CGFloat, duration: TimeInterval = Motion.hover) {
        guard !Motion.reduced else { alphaValue = alpha; return }
        Motion.run(duration) { animator().alphaValue = alpha }
    }

    /// Opens out of `anchor`, in the view's coordinates, or its center.
    func appear(from anchor: NSPoint? = nil) {
        guard !Motion.reduced else { alphaValue = 1; return }
        alphaValue = 0
        scale(from: Self.closedScale, to: 1, around: anchor, duration: Motion.open)
        transition(to: 1, duration: Motion.open)
    }

    /// Closes the way it opened, back into `anchor`.
    func disappear(into anchor: NSPoint? = nil, completion: @escaping () -> Void = {}) {
        guard !Motion.reduced else { alphaValue = 0; completion(); return }
        scale(from: 1, to: Self.closedScale, around: anchor, duration: Motion.open)
        Motion.run(Motion.open, { animator().alphaValue = 0 }, completion: completion)
    }

    /// Glides sideways from an earlier place to where the view is now. Only the picture moves,
    /// so a layout pass on the way can't cut it short.
    func glide(from oldX: CGFloat) {
        let distance = oldX - frame.minX
        guard !Motion.reduced, abs(distance) > 0.5, let layer else { return }
        let animation = CABasicAnimation(keyPath: "transform.translation.x")
        animation.fromValue = distance
        animation.toValue = 0
        animation.isAdditive = true
        animation.duration = Motion.open
        animation.timingFunction = Motion.curve
        layer.add(animation, forKey: "glide")
    }

    /// A short press, for buttons: slightly smaller, then back.
    func press() { scale(from: Self.closedScale, to: 1, around: nil, duration: Motion.open) }

    /// Scales the picture of the view without touching its frame.
    private func scale(from start: CGFloat, to end: CGFloat, around anchor: NSPoint?, duration: TimeInterval) {
        wantsLayer = true
        guard let layer else { return }
        Motion.animate(layer, "transform", from: scaling(start, around: anchor), to: scaling(end, around: anchor), duration: duration)
    }

    /// AppKit anchors layers at their corner, so scale around another point by hand.
    private func scaling(_ scale: CGFloat, around anchor: NSPoint?) -> CATransform3D {
        let point = convertToLayer(anchor ?? NSPoint(x: bounds.midX, y: bounds.midY))
        var t = CATransform3DMakeTranslation(point.x, point.y, 0)
        t = CATransform3DScale(t, scale, scale, 1)
        return CATransform3DTranslate(t, -point.x, -point.y, 0)
    }
}
