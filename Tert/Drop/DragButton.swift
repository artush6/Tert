import AppKit

/// A button that can also be dragged: a tab's title or a pane's handle. A click without
/// moving works as usual. Letting go outside every window calls `droppedAway`.
final class DragButton: Button, NSDraggingSource {
    /// What the drag carries and how it looks under the pointer.
    struct Cargo {
        let type: NSPasteboard.PasteboardType
        let value: String
        let image: NSImage
        /// Replaces `image` outside the windows. Drawn only when needed.
        var imageAway: () -> NSImage? = { nil }
    }

    var cargo: () -> Cargo? = { nil }
    /// Receives the pointer's position on screen.
    var droppedAway: ((NSPoint) -> Void)?

    private var start: NSPoint?
    private var current: Cargo?
    private var isAway = false
    /// The tab strip rebuilds its titles while a drop is handled, so the drag keeps its source alive.
    private static var dragging: DragButton?

    // Without this the title bar would move the window instead.
    override var mouseDownCanMoveWindow: Bool { false }

    // NSButton would run its own tracking loop and never report a drag.
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control), let menu = menu(for: event) {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
            return
        }
        start = event.locationInWindow
        highlight(true)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let point = event.locationInWindow
        guard hypot(point.x - start.x, point.y - start.y) > 3, let cargo = cargo() else { return }
        self.start = nil
        highlight(false)
        let item = NSPasteboardItem()
        item.setString(cargo.value, forType: cargo.type)
        let dragged = NSDraggingItem(pasteboardWriter: item)
        dragged.setDraggingFrame(Self.frame(of: cargo.image, at: convert(point, from: nil)), contents: cargo.image)
        current = cargo
        isAway = false
        Self.dragging = self
        alphaValue = 0.4
        beginDraggingSession(with: [dragged], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        start = nil
        highlight(false)
        if bounds.contains(convert(event.locationInWindow, from: nil)) { invoke() }
    }

    /// Hangs the image from the pointer, like something held by its top edge.
    private static func frame(of image: NSImage, at point: NSPoint, flipped: Bool = true) -> NSRect {
        let grip: CGFloat = 12
        let top = flipped ? point.y - grip : point.y + grip - image.size.height
        return NSRect(origin: NSPoint(x: point.x - image.size.width / 2, y: top), size: image.size)
    }

    // MARK: While dragging

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }

    func draggingSession(_ session: NSDraggingSession, movedTo point: NSPoint) {
        guard droppedAway != nil, let current else { return }
        let away = !Self.isInsideReader(point)
        guard away != isAway else { return }
        isAway = away
        // Outside, letting go does something, so the image must not fly back.
        session.animatesToStartingPositionsOnCancelOrFail = !away
        guard let image = away ? current.imageAway() : current.image else { return }
        session.enumerateDraggingItems(options: [], for: nil, classes: [NSPasteboardItem.self], searchOptions: [:]) { item, _, _ in
            item.setDraggingFrame(Self.frame(of: image, at: point, flipped: false), contents: image)
        }
    }

    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        // Escape also ends a drag without an operation, but with the mouse button still down.
        let cancelled = NSEvent.pressedMouseButtons & 1 == 1
        finish(at: point, landed: operation != [], cancelled: cancelled)
    }

    func finish(at point: NSPoint, landed: Bool, cancelled: Bool) {
        alphaValue = 1
        current = nil
        if !landed, !cancelled, !Self.isInsideReader(point) { droppedAway?(point) }
        Self.dragging = nil
    }

    private static func isInsideReader(_ point: NSPoint) -> Bool {
        NSApp.windows.contains { $0.isVisible && $0.contentViewController is Reader && $0.frame.contains(point) }
    }
}
