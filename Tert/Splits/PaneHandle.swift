import AppKit

/// Drags a pane to another place in the window. A click without moving opens its menu.
final class PaneHandle: Button, NSDraggingSource {
    /// Identifies the drag as one of Tert's own panes, carrying its number.
    static let pasteboardType = NSPasteboard.PasteboardType("local.tert.pane")

    /// The pane's number and a picture of it to show under the pointer.
    var content: () -> (pane: Int, image: NSImage)? = { nil }
    private var start: NSPoint?

    // NSButton would run its own tracking loop and never report a drag.
    override func mouseDown(with event: NSEvent) { start = event.locationInWindow }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let point = event.locationInWindow
        guard hypot(point.x - start.x, point.y - start.y) > 3, let content = content() else { return }
        self.start = nil
        let item = NSPasteboardItem()
        item.setString(String(content.pane), forType: Self.pasteboardType)
        let dragged = NSDraggingItem(pasteboardWriter: item)
        let pointer = convert(point, from: nil)
        let size = content.image.size
        dragged.setDraggingFrame(NSRect(x: pointer.x - size.width / 2, y: pointer.y - 12, width: size.width, height: size.height),
                                 contents: content.image)
        beginDraggingSession(with: [dragged], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        start = nil
        invoke()
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }
}
