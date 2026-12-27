import AppKit

/// The small floating label that says what letting go would do.
final class DropHint: NSView {
    static let height: CGFloat = 36
    override var isFlipped: Bool { true }

    private let shape = Floating()
    private let icon = NSImageView()
    private let title = label("", 13, weight: .medium, color: .ink)
    private let padding: CGFloat = 14
    private let iconWidth: CGFloat = 20
    private let gap: CGFloat = 7

    override init(frame: NSRect) {
        super.init(frame: frame)
        icon.symbolConfiguration = .init(pointSize: 14, weight: .medium)
        icon.contentTintColor = .ink
        title.alignment = .left
        addSubview(shape)
        [icon, title].forEach { shape.content.addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// The width that shows the whole title.
    var preferredWidth: CGFloat {
        // A text field truncates unless it has a little more room than the text itself.
        let titleWidth = title.attributedStringValue.size().width.rounded(.up) + 8
        return 2 * padding + iconWidth + gap + titleWidth
    }

    func show(_ hint: DropTarget.Hint) {
        title.stringValue = hint.title
        icon.image = NSImage(systemSymbolName: hint.symbol, accessibilityDescription: nil)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        shape.frame = bounds
        icon.frame = NSRect(x: padding, y: 8, width: iconWidth, height: 20)
        let titleStart = icon.frame.maxX + gap
        title.frame = NSRect(x: titleStart, y: 10, width: max(0, bounds.width - titleStart - padding), height: 17)
    }
}
