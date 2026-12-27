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
        let shape = NSBezierPath(roundedRect: card, xRadius: Shape.cornerLimit, yRadius: Shape.cornerLimit)
        NSColor.canvas.setFill()
        shape.fill()
        (chosen ? NSColor.ink : NSColor.outline).setStroke()
        shape.lineWidth = chosen ? 1.5 : 1
        shape.stroke()

        // A miniature header: traffic lights, navigation group, tabs, view group.
        let y = card.minY + 16, h: CGFloat = 16
        for i in 0..<3 {
            NSColor.ink(0.18, 0.3).setFill()
            NSBezierPath(ovalIn: NSRect(x: card.minX + 12 + CGFloat(i) * 8, y: y + 5, width: 6, height: 6)).fill()
        }
        func capsule(_ rect: NSRect, _ color: NSColor) {
            color.setFill()
            NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2).fill()
        }
        func dots(from start: CGFloat, count: Int) {
            for index in 0..<count {
                capsule(NSRect(x: start + CGFloat(index) * 10, y: y + 5, width: 6, height: 6), .ink(0.3, 0.4))
            }
        }
        let navigation = card.minX + 44
        let actions = card.maxX - 12 - 26
        dots(from: navigation, count: 2)
        dots(from: actions, count: 3)

        // The selected tab, and the title of another one.
        let start = navigation + 22
        let tabWidth = style == .wide ? (actions - 8 - start) / 2 : 30
        capsule(NSRect(x: start, y: y, width: tabWidth, height: h), .tabFill)
        for index in 0..<2 {
            let title = NSRect(x: start + CGFloat(index) * tabWidth + 7, y: y + 6, width: 16, height: 4)
            capsule(title, .ink(index == 0 ? 0.6 : 0.22, index == 0 ? 0.7 : 0.3))
        }

        // A page below the header, with the thin edge it has in the reader.
        let page = NSRect(x: card.midX - 34, y: y + h + 10, width: 68, height: card.maxY - 1 - (y + h + 10))
        NSColor.white.setFill()
        page.fill()
        NSColor.pageEdge.setFill()
        page.frame()
    }
}
