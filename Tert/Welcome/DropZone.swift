import AppKit

/// The empty welcome screen: a dashed drop area that says what Tert can open.
final class DropZone: NSView {
    override var isFlipped: Bool { true }
    private let icon = NSImageView()
    private let title = label("Drop a document to start reading", 15, weight: .medium, color: .ink)
    private let types = label("PDF  ·  EPUB  ·  LaTeX  ·  Markdown  ·  Text  ·  Word  ·  Images", 12, color: .secondaryLabelColor)
    private let circle = Surface()

    override init(frame: NSRect) {
        super.init(frame: frame)
        circle.fill = .ink(0.05, 0.08)
        icon.image = NSImage(systemSymbolName: "arrow.down.document", accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "arrow.down.doc", accessibilityDescription: nil)
        icon.symbolConfiguration = .init(pointSize: 24, weight: .light)
        icon.contentTintColor = .secondaryLabelColor
        [circle, icon, title, types].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let w = bounds.width, mid = bounds.height / 2
        circle.frame = NSRect(x: w / 2 - 32, y: mid - 74, width: 64, height: 64)
        circle.radius = 32
        icon.frame = circle.frame.inset(14, 14)
        title.frame = NSRect(x: 16, y: mid + 6, width: w - 32, height: 20)
        types.frame = NSRect(x: 16, y: mid + 32, width: w - 32, height: 17)
    }
    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.inset(1, 1), xRadius: 22, yRadius: 22)
        NSColor.ink(0.02, 0.03).setFill()
        shape.fill()
        NSColor.ink(0.16, 0.2).setStroke()
        shape.lineWidth = 1.5
        shape.setLineDash([6, 5], count: 2, phase: 0)
        shape.stroke()
    }
}
