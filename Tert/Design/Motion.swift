import AppKit

/// Shared timing for every animation in Tert. One curve and three durations keep the app
/// feeling consistent. Every helper falls back to an instant change when Reduce Motion is on.
enum Motion {
    static var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// Starts quickly and settles softly, with no overshoot. Used for movement and fades.
    static let curve = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
    static let quick: TimeInterval = 0.16
    static let standard: TimeInterval = 0.28
    static let slow: TimeInterval = 0.42

    /// Keep buttons anchored while their parent slides on or off screen.
    static func withoutAnimation(_ changes: () -> Void) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            context.allowsImplicitAnimation = false
            changes()
        }
    }

    /// Runs `changes` inside an animation group. Use `view.animator()` inside for frames and alpha.
    static func run(_ duration: TimeInterval = standard, _ changes: () -> Void, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = reduced ? 0 : duration
            context.timingFunction = curve
            context.allowsImplicitAnimation = !reduced
            changes()
        }, completionHandler: completion)
    }
}

extension NSView {
    /// Fades to `alpha` with the shared curve.
    func transition(to alpha: CGFloat, duration: TimeInterval = Motion.quick) {
        guard !Motion.reduced else { alphaValue = alpha; return }
        Motion.run(duration) { animator().alphaValue = alpha }
    }

    /// Fades in from slightly smaller, centered on the view. For things that pop into place.
    func appear(scale: CGFloat = 0.97, delay: TimeInterval = 0, duration: TimeInterval = Motion.standard) {
        guard !Motion.reduced else { alphaValue = 1; return }
        alphaValue = 0
        let start = { [weak self] in
            guard let self else { return }
            self.grow(from: scale, duration: duration)
            self.transition(to: 1, duration: duration * 0.8)
        }
        if delay > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: start) } else { start() }
    }

    /// Scales from `scale` to full size around the center, without touching the view's frame.
    func grow(from scale: CGFloat, duration: TimeInterval = Motion.standard) {
        guard !Motion.reduced, scale != 1 else { return }
        wantsLayer = true
        guard let layer else { return }
        let animation = CABasicAnimation(keyPath: "transform")
        animation.fromValue = centeredScale(scale)
        animation.toValue = CATransform3DIdentity
        animation.duration = duration
        animation.timingFunction = Motion.curve
        layer.add(animation, forKey: "grow")
    }

    /// A short springy press, for buttons. Starts slightly smaller and settles at full size.
    func press() {
        guard !Motion.reduced else { return }
        wantsLayer = true
        guard let layer else { return }
        let spring = CASpringAnimation(keyPath: "transform")
        spring.fromValue = centeredScale(0.9)
        spring.toValue = CATransform3DIdentity
        spring.damping = 14
        spring.stiffness = 420
        spring.mass = 0.7
        spring.duration = spring.settlingDuration
        layer.add(spring, forKey: "press")
    }

    /// AppKit anchors layers at their corner, so scale around the middle by hand.
    private func centeredScale(_ scale: CGFloat) -> CATransform3D {
        let w = bounds.width / 2, h = bounds.height / 2
        var t = CATransform3DMakeTranslation(w, h, 0)
        t = CATransform3DScale(t, scale, scale, 1)
        return CATransform3DTranslate(t, -w, -h, 0)
    }
}
