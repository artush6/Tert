import AppKit

/// The window's root view. Accepts dropped files and outlines the window while
/// something is dragged over it, so it is clear the drop will open the file.
final class DropSurface: Surface {
    var accept: ([URL]) -> Void = { _ in }
    private let outline = Surface()

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
        outline.radius = 16
        outline.fill = .ink(0.03, 0.05)
        outline.border = .ink(0.3, 0.4)
        outline.alphaValue = 0
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        outline.frame = bounds.inset(6, 6)
    }
    private func highlight(_ on: Bool) {
        if on && outline.superview !== self || on && subviews.last !== outline {
            addSubview(outline)
            outline.frame = bounds.inset(6, 6)
        }
        outline.transition(to: on ? 1 : 0)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { highlight(true); return .copy }
    override func draggingExited(_ sender: NSDraggingInfo?) { highlight(false) }
    override func draggingEnded(_ sender: NSDraggingInfo) { highlight(false) }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlight(false)
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty else { return false }
        accept(urls)
        return true
    }
}
