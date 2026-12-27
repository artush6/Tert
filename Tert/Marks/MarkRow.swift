import AppKit

/// One mark. Closed it is a short line. Open it also shows the page number and the title.
final class MarkRow: NSView {
    override var isFlipped: Bool { true }

    let entry: ContentsEntry
    var choose: () -> Void = {}
    var isCurrent = false { didSet { if isCurrent != oldValue { style() } } }
    /// The pointer is on this row of the open list. `PageMarks` decides.
    var isPointed = false { didSet { if isPointed != oldValue { style() } } }
    private let shape = Surface()
    private let line = Surface()
    private let paperMark = PaperMark()
    /// Where there is paper behind the closed row, in the row's coordinates.
    var paper: [NSRect] {
        get { paperMark.paper }
        set { paperMark.paper = newValue }
    }
    private let number: NSTextField
    private let title: NSTextField
    /// Sections are indented as in the side bar. Deeper levels would leave no room for the title.
    private var depth: CGFloat { CGFloat(min(entry.level, 2)) }

    init(_ entry: ContentsEntry) {
        self.entry = entry
        number = label(String(entry.page + 1), 12, color: .secondaryLabelColor)
        title = label(entry.title, 13)
        super.init(frame: .zero)
        number.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        number.alignment = .right
        title.alignment = .left
        title.lineBreakMode = .byTruncatingTail
        line.radius = 1
        [shape, line, paperMark, number, title].forEach { addSubview($0) }
        [shape, number, title].forEach { $0.alphaValue = 0 }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("\(entry.title), page \(entry.page + 1)")
        style()
    }
    required init?(coder: NSCoder) { fatalError() }

    func setOpen(_ open: Bool, animated: Bool) {
        // The open list lies on its own card, not on the paper.
        (animated ? paperMark.animator() : paperMark).alphaValue = open ? 0 : 1
        for view in [shape, number, title] { (animated ? view.animator() : view).alphaValue = open ? 1 : 0 }
        style()
    }

    override func layout() {
        super.layout()
        shape.frame = bounds.inset(0, 1)
        shape.radius = Shape.radius(for: shape.frame.size)
        let numberWidth = max(26, number.attributedStringValue.size().width.rounded(.up) + 6)
        number.frame = NSRect(x: 8, y: 7, width: numberWidth, height: 16)
        let start = number.frame.maxX + 6 + depth * 14
        paperMark.frame = bounds
        title.frame = NSRect(x: start, y: 6, width: max(0, bounds.width - 40 - start), height: 18)
        placeLine()
    }

    private func placeLine() {
        let length: CGFloat = isCurrent ? 22 : (isPointed ? 18 : 13 - depth * 3)
        let thickness: CGFloat = isCurrent ? 3 : 2
        line.frame = NSRect(x: bounds.width - 8 - length, y: ((bounds.height - thickness) / 2).rounded(),
                            width: length, height: thickness)
        paperMark.line = line.frame
    }

    private func style() {
        line.fill = isCurrent || isPointed ? .ink : .quietMark
        paperMark.fill = line.fill
        shape.fade(to: isPointed ? .hoverFill : .clear)
        title.textColor = isCurrent || isPointed ? .ink : .secondaryLabelColor
        title.font = .systemFont(ofSize: 13, weight: isCurrent ? .medium : .regular)
        setAccessibilitySelected(isCurrent)
        placeLine()
    }

    override func mouseDown(with event: NSEvent) { choose() }
    override func accessibilityPerformPress() -> Bool { choose(); return true }
}
