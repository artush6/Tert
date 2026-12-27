import AppKit

/// The side bar's right edge. Dragging it resizes the side bar and the thumbnails in it.
final class Grip: NSView {
    var resize: (CGFloat) -> Void = { _ in }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }
    override func mouseDragged(with event: NSEvent) {
        // Measure from the window so the width follows the pointer exactly.
        guard let root = window?.contentView, let panel = superview else { return }
        let x = root.convert(event.locationInWindow, from: nil).x
        resize(x - panel.convert(panel.bounds, to: root).minX)
    }
}
