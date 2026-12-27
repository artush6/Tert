import AppKit

/// Clips the tab strip and scrolls it sideways with the wheel or trackpad. Tabs that don't fit
/// fade out at the edge, which also shows that there are more.
/// Its first subview is the strip (`Reader.tabLine`).
final class TabViewport: Surface {
    private static let fadeWidth: CGFloat = 22
    private let fade = CAGradientLayer()
    var position: CGFloat = 0
    var line: NSView? { subviews.first }
    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
        wantsLayer = true
        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 1, y: 0.5)
    }
    required init?(coder: NSCoder) { fatalError() }
    /// Scrolls just enough to show `rect` (in strip coordinates).
    func reveal(_ rect: NSRect) {
        if rect.minX < position { position = rect.minX }
        if rect.maxX > position + bounds.width { position = rect.maxX - bounds.width }
        place()
    }
    func place() {
        position = min(max(0, (line?.frame.width ?? 0) - bounds.width), max(0, position))
        line?.setFrameOrigin(NSPoint(x: -position.rounded(), y: 0))
        fadeEdges()
    }

    /// Only an edge with tabs beyond it fades.
    private func fadeEdges() {
        let hidden = (line?.frame.width ?? 0) - bounds.width
        let before = position > 1, after = hidden - position > 1
        guard before || after, bounds.width > 2 * Self.fadeWidth else { layer?.mask = nil; return }
        let share = NSNumber(value: Double(Self.fadeWidth / bounds.width))
        let shown = CGColor(gray: 0, alpha: 1), gone = CGColor(gray: 0, alpha: 0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fade.frame = bounds
        fade.locations = [0, share, NSNumber(value: 1 - share.doubleValue), 1]
        fade.colors = [before ? gone : shown, shown, shown, after ? gone : shown]
        layer?.mask = fade
        CATransaction.commit()
    }
    override func layout() { super.layout(); place() }
    override func scrollWheel(with event: NSEvent) {
        let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
        position -= delta * (event.hasPreciseScrollingDeltas ? 1 : 25)
        place()
    }
}
