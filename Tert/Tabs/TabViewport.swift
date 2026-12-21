import AppKit

/// Clips the tab strip and scrolls it sideways with the wheel or trackpad.
/// Its first subview is the strip (`Reader.tabLine`).
final class TabViewport: Surface {
    var position: CGFloat = 0
    var line: NSView? { subviews.first }
    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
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
    }
    override func layout() { super.layout(); place() }
    override func scrollWheel(with event: NSEvent) {
        let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
        position -= delta * (event.hasPreciseScrollingDeltas ? 1 : 25)
        place()
    }
}
