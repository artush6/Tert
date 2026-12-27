import AppKit

/// One line of the contents: a title, indented by level, and its page number.
final class ContentsRow: Surface {
    var choose: () -> Void = {}
    private(set) var isCurrent = false
    private let shape = Surface()
    private let title = label("", 13)
    private let page = label("", 12, color: .secondaryLabelColor)
    private var level = 0
    private var over = false
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        title.alignment = .left
        title.lineBreakMode = .byTruncatingTail
        page.alignment = .right
        page.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        [shape, title, page].forEach { addSubview($0) }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        style()
    }
    required init?(coder: NSCoder) { fatalError() }

    func mark(isCurrent new: Bool) {
        guard new != isCurrent else { return }
        isCurrent = new
        style()
    }

    func show(_ entry: ContentsEntry, isCurrent new: Bool) {
        title.stringValue = entry.title
        page.stringValue = String(entry.page + 1)
        toolTip = entry.title
        // Rows are reused, so the pointer may have left with the previous entry.
        over = false
        isCurrent = new
        // Deeply nested titles would have no room left.
        level = min(entry.level, 4)
        setAccessibilityLabel("\(entry.title), page \(entry.page + 1)")
        needsLayout = true
        style(fading: false)
    }

    override func layout() {
        super.layout()
        shape.frame = bounds.inset(12, 1)
        shape.radius = Shape.radius(for: shape.frame.size)
        let pageWidth: CGFloat = 40
        page.frame = NSRect(x: shape.frame.maxX - pageWidth - 13, y: 9, width: pageWidth, height: 16)
        let start = shape.frame.minX + 14 + CGFloat(level) * 16
        title.frame = NSRect(x: start, y: 8, width: max(0, page.frame.minX - start + 8), height: 18)
    }

    private func style(fading: Bool = true) {
        let color = isCurrent ? NSColor.selectedFill : (over ? .hoverFill : .clear)
        let edge = isCurrent ? NSColor.selectedEdge : nil
        if fading { shape.fade(to: color, border: edge) } else { shape.fill = color; shape.border = edge }
        title.textColor = isCurrent || over ? .ink : .secondaryLabelColor
        title.font = .systemFont(ofSize: 13, weight: isCurrent ? .medium : .regular)
        setAccessibilitySelected(isCurrent)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .mouseEnteredAndExited, .activeInKeyWindow], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { over = true; style() }
    override func mouseExited(with event: NSEvent) { over = false; style() }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func mouseDown(with event: NSEvent) { choose() }
    override func accessibilityPerformPress() -> Bool { choose(); return true }
}
