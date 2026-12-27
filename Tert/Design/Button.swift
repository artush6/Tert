import AppKit

/// Tert's one button: an SF Symbol or a title on a soft capsule that shows on hover, press and
/// selection. `Shape` decides its corners. Closures instead of target/action keep call sites short.
class Button: NSButton {
    /// `plain` shows a soft fill on hover, `clear` draws nothing.
    enum Style { case plain, clear }
    override class var cellClass: AnyClass? { get { InsetCell.self } set {} }

    var invoke: () -> Void = {}
    /// Right-click or Control-click. Receives the pointer's position in the window.
    var context: ((NSPoint) -> Void)?
    /// Called when the pointer enters (true) or leaves (false).
    var hovered: ((Bool) -> Void)?
    var selected = false {
        didSet {
            guard selected != oldValue else { return }
            needsDisplay = true
            tint()
            selectionChanged()
        }
    }
    var selectionChanged: () -> Void = {}
    /// Gray until it's under the pointer or selected.
    var isQuiet = false { didSet { tint() } }
    var style = Style.plain { didSet { needsDisplay = true } }
    /// An opaque color under the hover shape, for a button that covers text.
    var backing: NSColor? { didSet { needsDisplay = true } }
    /// A springy press on click. Off for text-like buttons such as tab titles.
    var bounces = true
    /// Keeps the title clear of controls laid over the button's ends (tab close buttons).
    var titleInset: CGFloat {
        get { (cell as? InsetCell)?.inset ?? 0 }
        set { (cell as? InsetCell)?.inset = newValue; needsDisplay = true }
    }
    /// Under the pointer, or reached with the arrow keys in a menu.
    private(set) var over = false
    private var isPainted = false
    private var tracking: NSTrackingArea?

    init(_ symbol: String?, _ tip: String, _ action: @escaping () -> Void = {}) {
        super.init(frame: .zero)
        wantsLayer = true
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
        imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        tint()
    }

    private func tint() { contentTintColor = isQuiet && !over && !selected ? .secondaryLabelColor : .ink }

    /// Shows a word next to the icon, or only the icon with nil.
    func setLabel(_ text: String?, size: CGFloat = 13, trailingIcon: Bool = false) {
        guard title != text ?? "" else { return }
        // A plain title takes the icon's color, also when that changes.
        title = text ?? ""
        font = .systemFont(ofSize: size)
        imageHugsTitle = true
        imagePosition = text == nil ? .imageOnly : (trailingIcon ? .imageTrailing : .imageLeading)
        (cell as? InsetCell)?.imageGap = text == nil ? 0 : 6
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

    override func rightMouseDown(with event: NSEvent) {
        if let context { context(event.locationInWindow) } else { super.rightMouseDown(with: event) }
    }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control), let context { context(event.locationInWindow) }
        else { super.mouseDown(with: event) }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { setOver(true) }
    override func mouseExited(with event: NSEvent) { setOver(false) }
    func setOver(_ new: Bool) {
        over = new
        needsDisplay = true
        if isQuiet { tint() }
        hovered?(new)
    }

    /// The layer draws the shape below the title, so its color can fade.
    override func draw(_ dirtyRect: NSRect) {
        var color = NSColor.clear
        var edge: NSColor?
        if style == .plain {
            if isHighlighted { color = .pressedFill }
            else if selected { color = .selectedFill }
            else if over && isEnabled { color = .hoverFill }
            if selected { edge = .selectedEdge }
        }
        Shape.paint(self, fill: backing.map { color.composited(over: $0) } ?? color, edge: edge,
                    radius: Shape.radius(for: bounds.size), fading: isPainted)
        isPainted = true
        super.draw(dirtyRect)
    }
}

/// Draws the button's title and image inside a horizontally inset frame, and keeps
/// SF Symbols whole on displays of any scale.
final class InsetCell: NSButtonCell {
    var inset: CGFloat = 0
    /// Extra space between an icon and the title beside it.
    var imageGap: CGFloat = 0
    /// Moves the icon and the title apart, whichever comes first.
    private var imageShift: CGFloat { imagePosition == .imageTrailing ? imageGap / 2 : -imageGap / 2 }
    override func drawTitle(_ title: NSAttributedString, withFrame frame: NSRect, in controlView: NSView) -> NSRect {
        super.drawTitle(title, withFrame: frame.offsetBy(dx: -imageShift, dy: 0), in: controlView)
    }
    override func drawInterior(withFrame frame: NSRect, in controlView: NSView) {
        super.drawInterior(withFrame: frame.inset(inset, 0), in: controlView)
    }

    /// AppKit passes the symbol's alignment rectangle, which is shorter than its artwork.
    /// In a window on a 1x display it also clips to that rectangle, cutting off the top and
    /// bottom of the icon. Pass the frame of the whole image, so there is nothing to cut.
    override func drawImage(_ image: NSImage, withFrame frame: NSRect, in controlView: NSView) {
        let alignment = image.alignmentRect
        let spaceAbove = image.size.height - alignment.maxY
        let origin = NSPoint(x: frame.minX - alignment.minX + imageShift, y: frame.minY - spaceAbove)
        let whole = NSRect(origin: origin, size: image.size)
        // Start on a whole pixel. A half-pixel offset would blur thin strokes at 1x.
        let aligned = controlView.backingAlignedRect(whole, options: .alignAllEdgesNearest)
        super.drawImage(image, withFrame: NSRect(origin: aligned.origin, size: image.size), in: controlView)
    }
}
