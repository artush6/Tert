import AppKit

/// One command in a `MenuPanel`: an icon, a title, and at the end its shortcut or a short note.
final class MenuRow: Button {
    static let height: CGFloat = 34
    private let icon = NSImageView()
    private let text: NSTextField
    private let note: NSTextField

    init(_ title: String, symbol: String?, note end: String?, isSelected: Bool, _ action: @escaping () -> Void) {
        text = label(title, 13, color: .ink)
        note = label(end ?? "", 12, color: .secondaryLabelColor)
        super.init(nil, title, action)
        // The title is already visible.
        toolTip = nil
        bounces = false
        selected = isSelected
        setAccessibilitySelected(isSelected)
        text.alignment = .left
        note.alignment = .right
        icon.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        icon.symbolConfiguration = .init(pointSize: 13, weight: .regular)
        icon.contentTintColor = .secondaryLabelColor
        [icon, text, note].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// The icon and labels are decoration. The whole row is the button.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func layout() {
        super.layout()
        icon.frame = NSRect(x: 12, y: (bounds.height - 18) / 2, width: 20, height: 18)
        let start: CGFloat = icon.image == nil ? 14 : 42
        let noteWidth = note.stringValue.isEmpty ? 0 : note.attributedStringValue.size().width.rounded(.up) + 6
        note.frame = NSRect(x: bounds.width - 14 - noteWidth, y: (bounds.height - 16) / 2, width: noteWidth, height: 16)
        text.frame = NSRect(x: start, y: (bounds.height - 17) / 2, width: max(0, note.frame.minX - 6 - start), height: 17)
    }
}
