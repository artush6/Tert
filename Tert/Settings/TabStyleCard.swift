import AppKit

/// A clickable picture of one tab bar style: a tiny header drawn with the real proportions.
final class TabStyleCard: NSView {
    override var isFlipped: Bool { true }
    let style: TabBarStyle
    var choose: () -> Void = {}
    var chosen = false { didSet { needsDisplay = true; caption.textColor = chosen ? .ink : .secondaryLabelColor } }
    private let caption = label("", 12, weight: .medium, color: .secondaryLabelColor)
    private let detail = label("", 11, color: .tertiaryLabelColor)

    init(_ style: TabBarStyle) {
        self.style = style
        super.init(frame: .zero)
        caption.stringValue = style.title
        detail.stringValue = style.detail
        [caption, detail].forEach { addSubview($0) }
        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(style.title)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        caption.frame = NSRect(x: 0, y: bounds.height - 34, width: bounds.width, height: 16)
        detail.frame = NSRect(x: 0, y: bounds.height - 17, width: bounds.width, height: 15)
    }
    override func mouseDown(with event: NSEvent) { choose() }
    override func accessibilityPerformPress() -> Bool { choose(); return true }

    override func draw(_ dirtyRect: NSRect) {
        let card = NSRect(x: 1, y: 1, width: bounds.width - 2, height: bounds.height - 44)
        let shape = NSBezierPath(roundedRect: card, xRadius: 12, yRadius: 12)
        NSColor.canvas.setFill()
        shape.fill()
        (chosen ? NSColor.ink : NSColor.hairline).setStroke()
        shape.lineWidth = chosen ? 2 : 1
        shape.stroke()

        // A miniature header: traffic lights, navigation group, tabs, view group.
        let y = card.minY + 16, h: CGFloat = 16
        for i in 0..<3 {
            NSColor.ink(0.18, 0.3).setFill()
            NSBezierPath(ovalIn: NSRect(x: card.minX + 12 + CGFloat(i) * 8, y: y + 5, width: 6, height: 6)).fill()
        }
        let glass = NSColor.ink(0.08, 0.14)
        func capsule(_ r: NSRect, _ color: NSColor) {
            color.setFill()
            NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2).fill()
        }
        let nav = NSRect(x: card.minX + 40, y: y, width: 26, height: h)
        let tools = NSRect(x: card.maxX - 12 - 40, y: y, width: 40, height: h)
        capsule(nav, glass)
        capsule(tools, glass)
        let start = nav.maxX + 5
        let end = style == .wide ? tools.minX - 5 : start + 50
        capsule(NSRect(x: start, y: y, width: end - start, height: h), glass)
        let tabWidth = style == .wide ? (end - start - 16) / 2 : 19
        capsule(NSRect(x: start + 3, y: y + 3, width: tabWidth, height: h - 6), NSColor.ink(0.12, 0.2))
        capsule(NSRect(x: start + 5 + tabWidth, y: y + 3, width: tabWidth, height: h - 6), NSColor.ink(0.04, 0.06))

        // A page below the header.
        NSColor.white.setFill()
        let page = NSRect(x: card.midX - 34, y: y + h + 10, width: 68, height: card.maxY - (y + h + 10))
        NSBezierPath(rect: page).fill()
    }
}
