import AppKit

/// The line between two panes. Drag it to resize them. Double-click for equal sizes.
final class SplitDivider: NSView {
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    /// The pointer, in the split view's coordinates.
    var dragged: (NSPoint) -> Void = { _ in }
    var evened: () -> Void = {}
    private(set) var divider: SplitArrangement.Divider?

    private let line = Surface()
    /// How far the grab area reaches on each side of the line.
    private let reach: CGFloat = 4
    private var over = false
    private var dragging = false
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        line.fill = .separatorColor
        addSubview(line)
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(_ new: SplitArrangement.Divider) {
        if divider?.sideBySide != new.sideBySide { window?.invalidateCursorRects(for: self) }
        divider = new
        frame = new.sideBySide ? new.frame.insetBy(dx: -reach, dy: 0) : new.frame.insetBy(dx: 0, dy: -reach)
        placeLine()
    }

    /// The line thickens under the pointer to show it can move.
    private func placeLine() {
        guard let divider else { return }
        let active = over || dragging
        let thickness: CGFloat = active ? 3 : SplitArrangement.dividerWidth
        line.fill = active ? .dropEdge : .separatorColor
        line.frame = divider.sideBySide
            ? NSRect(x: (bounds.width - thickness) / 2, y: 0, width: thickness, height: bounds.height)
            : NSRect(x: 0, y: (bounds.height - thickness) / 2, width: bounds.width, height: thickness)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: divider?.sideBySide == false ? .resizeUpDown : .resizeLeftRight)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { over = true; placeLine() }
    override func mouseExited(with event: NSEvent) { over = false; placeLine() }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { evened() } else { dragging = true }
    }
    override func mouseDragged(with event: NSEvent) {
        guard dragging, let superview else { return }
        dragged(superview.convert(event.locationInWindow, from: nil))
    }
    override func mouseUp(with event: NSEvent) { dragging = false; placeLine() }
}
