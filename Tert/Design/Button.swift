import AppKit

/// Tert's one button: an SF Symbol or a title on a soft capsule that shows on hover,
/// press and selection. Closures instead of target/action keep call sites short.
class Button: NSButton {
    /// `plain` shows a soft fill on hover, `primary` is a solid ink capsule, `clear` draws nothing.
    enum Style { case plain, primary, clear }
    override class var cellClass: AnyClass? { get { InsetCell.self } set {} }

    var invoke: () -> Void = {}
    /// Right-click menu.
    var context: (() -> NSMenu)?
    /// Called when the pointer enters (true) or leaves (false).
    var hovered: ((Bool) -> Void)?
    var selected = false { didSet { if selected != oldValue { needsDisplay = true } } }
    var style = Style.plain { didSet { needsDisplay = true } }
    /// Corner radius of the hover shape. `nil` makes a capsule.
    var cornerRadius: CGFloat?
    /// A springy press on click. Off for text-like buttons such as tab titles.
    var bounces = true
    /// Keeps the title clear of controls laid over the button's ends (tab close buttons).
    var titleInset: CGFloat {
        get { (cell as? InsetCell)?.inset ?? 0 }
        set { (cell as? InsetCell)?.inset = newValue; needsDisplay = true }
    }
    private(set) var over = false
    private var tracking: NSTrackingArea?

    init(_ symbol: String?, _ tip: String, _ action: @escaping () -> Void = {}) {
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        title = ""
        toolTip = tip
        setAccessibilityLabel(tip)
        font = .systemFont(ofSize: 12, weight: .medium)
        if let symbol { setIcon(symbol) }
        invoke = action
        target = self
        self.action = #selector(run)
        focusRingType = .none
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Shows an SF Symbol. `fallback` covers symbols that older macOS versions don't have.
    func setIcon(_ name: String, fallback: String? = nil, size: CGFloat = 15, weight: NSFont.Weight = .regular) {
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: toolTip)
            ?? fallback.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: toolTip) }
        image = symbol?.withSymbolConfiguration(.init(pointSize: size, weight: weight, scale: .medium))
        imagePosition = .imageOnly
        contentTintColor = .ink
    }

    /// A text title in the given color, for buttons that read like links or labels.
    func setTitle(_ text: String, size: CGFloat = 12, weight: NSFont.Weight = .medium, color: NSColor = .ink) {
        attributedTitle = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
    }

    @objc private func run() {
        if bounces { press() }
        invoke()
    }
    override func menu(for event: NSEvent) -> NSMenu? { context?() ?? super.menu(for: event) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { over = true; needsDisplay = true; hovered?(true) }
    override func mouseExited(with event: NSEvent) { over = false; needsDisplay = true; hovered?(false) }

    override func draw(_ dirtyRect: NSRect) {
        let radius = cornerRadius ?? min(bounds.width, bounds.height) / 2
        let shape = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        switch style {
        case .primary:
            NSColor.ink.withAlphaComponent(isHighlighted ? 0.78 : (over ? 0.88 : 1)).setFill()
            shape.fill()
        case .plain:
            let fill: NSColor? = isHighlighted ? .pressedFill : (selected ? .selectedFill : (over && isEnabled ? .hoverFill : nil))
            if let fill { fill.setFill(); shape.fill() }
        case .clear:
            break
        }
        super.draw(dirtyRect)
    }
}

/// Draws the button's title and image inside a horizontally inset frame, and keeps
/// SF Symbols whole on displays of any scale.
final class InsetCell: NSButtonCell {
    var inset: CGFloat = 0
    override func drawInterior(withFrame frame: NSRect, in controlView: NSView) {
        super.drawInterior(withFrame: frame.inset(inset, 0), in: controlView)
    }

    /// AppKit passes the symbol's alignment rectangle, which is shorter than its artwork.
    /// In a window on a 1x display it also clips to that rectangle, cutting off the top and
    /// bottom of the icon. Pass the frame of the whole image, so there is nothing to cut.
    override func drawImage(_ image: NSImage, withFrame frame: NSRect, in controlView: NSView) {
        let alignment = image.alignmentRect
        let spaceAbove = image.size.height - alignment.maxY
        let origin = NSPoint(x: frame.minX - alignment.minX, y: frame.minY - spaceAbove)
        let whole = NSRect(origin: origin, size: image.size)
        // Start on a whole pixel. A half-pixel offset would blur thin strokes at 1x.
        let aligned = controlView.backingAlignedRect(whole, options: .alignAllEdgesNearest)
        super.drawImage(image, withFrame: NSRect(origin: aligned.origin, size: image.size), in: controlView)
    }
}
