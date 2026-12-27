import AppKit

/// One page in the side bar: the page with a thin edge and its number underneath, on a soft
/// gray tile when it's the current page or under the pointer.
final class PageThumbnail: Surface {
    /// What the tile adds to the page's own size.
    static let surrounding = NSSize(width: 24, height: 38)

    let image = NSImageView()
    let caption = label("", 11, color: .secondaryLabelColor)
    var choose: () -> Void = {}
    /// Width over height of the page, so the white sheet has the page's shape before it renders.
    var aspect: CGFloat = 0.75 { didSet { needsLayout = true } }
    /// The width a page of the usual shape gets.
    var pageWidth: CGFloat = 128 { didSet { needsLayout = true } }
    var current = false { didSet { if current != oldValue { style() } } }
    private let tile = Surface()
    private var over = false
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        tile.radius = Shape.cornerLimit
        image.imageScaling = .scaleAxesIndependently
        image.wantsLayer = true
        if let layer = image.layer {
            layer.backgroundColor = NSColor.white.cgColor
            layer.borderColor = NSColor.pageEdge.cgColor
            layer.borderWidth = 1
            layer.cornerRadius = 2
            layer.masksToBounds = true
        }
        [tile, image, caption].forEach { addSubview($0) }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        style()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let room = NSSize(width: pageWidth, height: max(1, bounds.height - Self.surrounding.height))
        let scale = min(room.width / max(0.2, aspect), room.height)
        let size = NSSize(width: scale * aspect, height: scale)
        let page = NSRect(x: (bounds.width - size.width) / 2, y: 12 + (room.height - size.height) / 2,
                          width: size.width, height: size.height).integral
        image.frame = page
        let tileWidth = page.width + Self.surrounding.width
        tile.frame = NSRect(x: (bounds.width - tileWidth) / 2, y: 0, width: tileWidth, height: bounds.height).integral
        caption.frame = NSRect(x: 0, y: bounds.height - 21, width: bounds.width, height: 15)
    }

    private func style() {
        tile.fade(to: current ? .selectedFill : (over ? .hoverFill : .clear), border: current ? .selectedEdge : nil)
        caption.textColor = current || over ? .ink : .secondaryLabelColor
        caption.font = .monospacedDigitSystemFont(ofSize: 11, weight: current ? .medium : .regular)
        setAccessibilitySelected(current)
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
