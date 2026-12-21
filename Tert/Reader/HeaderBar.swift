import AppKit

/// The transparent strip across the top of the reader that holds the glass control groups.
/// Its empty parts drag the window like a title bar, and scrolling over it scrolls the page below.
final class HeaderBar: Surface {
    /// The view that should receive scrolling at a point in the bar.
    var scrollTarget: (NSPoint) -> NSView? = { _ in nil }
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { window?.performZoom(nil) }
        else { window?.performDrag(with: event) }
    }
    override func scrollWheel(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let target = scrollTarget(point) { target.scrollWheel(with: event) } else { super.scrollWheel(with: event) }
    }
}
