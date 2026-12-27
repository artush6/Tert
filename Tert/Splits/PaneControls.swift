import AppKit

/// The floating buttons in a pane's corner. They show while the pointer is over a split pane.
final class PaneControls: NSView {
    static let size = NSSize(width: 136, height: 36)
    override var isFlipped: Bool { true }

    let handle = DragButton("arrow.up.and.down.and.arrow.left.and.right", "Drag to Move   ·   Click for Options")
    let splitRight = Button("rectangle.split.2x1", "Split Right")
    let splitBelow = Button("rectangle.split.1x2", "Split Below")
    let close = Button("xmark", "Close This Pane")
    private let shape = Floating()

    override init(frame: NSRect) {
        super.init(frame: NSRect(origin: frame.origin, size: Self.size))
        addSubview(shape)
        shape.frame = bounds
        handle.setIcon("arrow.up.and.down.and.arrow.left.and.right", size: 12, weight: .medium)
        splitRight.setIcon("rectangle.split.2x1", size: 13)
        splitBelow.setIcon("rectangle.split.1x2", size: 13)
        close.setIcon("xmark", size: 11, weight: .semibold)
        for (index, button) in [handle, splitRight, splitBelow, close].enumerated() {
            button.frame = NSRect(x: 4 + CGFloat(index) * 32, y: 4, width: 32, height: 28)
            shape.content.addSubview(button)
        }
        alphaValue = 0
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Invisible buttons must not take clicks meant for the page.
    override func hitTest(_ point: NSPoint) -> NSView? { alphaValue < 0.1 ? nil : super.hitTest(point) }
}
