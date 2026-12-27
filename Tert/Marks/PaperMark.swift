import AppKit

/// The part of a closed line that lies on paper. Paper stays white in the dark appearance, so
/// this part always has the light colors. It covers the normal line below it, and a line that
/// crosses the edge of a page changes color exactly there.
final class PaperMark: NSView {
    /// Where there is paper, in this view's coordinates.
    var paper: [NSRect] = [] { didSet { if paper != oldValue { needsDisplay = true } } }
    var line = NSRect.zero { didSet { if line != oldValue { needsDisplay = true } } }
    var fill = NSColor.quietMark { didSet { if fill != oldValue { needsDisplay = true } } }
    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        appearance = NSAppearance(named: .aqua)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard !paper.isEmpty else { return }
        let onPaper = NSBezierPath()
        paper.forEach { onPaper.appendRect($0) }
        onPaper.addClip()
        // White around the line keeps it readable on top of text.
        NSColor.canvas.setFill()
        NSBezierPath(roundedRect: line.insetBy(dx: -2, dy: -2), xRadius: 3, yRadius: 3).fill()
        fill.setFill()
        NSBezierPath(roundedRect: line, xRadius: 1, yRadius: 1).fill()
    }
}
