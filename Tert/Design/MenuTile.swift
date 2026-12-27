import AppKit

/// One choice in a grid of a `MenuPanel`: a picture, a short title, or both.
final class MenuTile: Button {
    private let picture = NSImageView()
    private let text: NSTextField?

    /// `name` is read out and shown as a tooltip when there is no visible title.
    init(_ name: String, picture image: NSImage?, title: String? = nil, isSelected: Bool,
         isEnabled available: Bool = true, _ action: @escaping () -> Void) {
        text = title.map { label($0, 12, color: isSelected ? .ink : .secondaryLabelColor) }
        super.init(nil, name, action)
        if title == name { toolTip = nil }
        bounces = false
        selected = isSelected
        isEnabled = available
        alphaValue = available ? 1 : 0.35
        setAccessibilitySelected(isSelected)
        picture.image = image
        picture.contentTintColor = isSelected ? .ink : .secondaryLabelColor
        addSubview(picture)
        if let text { addSubview(text) }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func layout() {
        super.layout()
        let imageHeight = picture.image?.size.height ?? 0
        let textHeight: CGFloat = text == nil ? 0 : 16
        let gap: CGFloat = imageHeight > 0 && textHeight > 0 ? 7 : 0
        let top = ((bounds.height - imageHeight - gap - textHeight) / 2).rounded()
        picture.frame = NSRect(x: 0, y: top, width: bounds.width, height: imageHeight)
        text?.frame = NSRect(x: 0, y: top + imageHeight + gap, width: bounds.width, height: textHeight)
    }
}
