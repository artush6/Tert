import AppKit

/// One page in the sidebar: a white page with a soft shadow, a ring when it's the
/// current page or hovered, and its number underneath.
final class PageThumbnail: Surface {
    let image = NSImageView()
    let caption = label("", 11, color: .secondaryLabelColor)
    var choose: () -> Void = {}
    /// Width over height of the page, so the white sheet has the page's shape before it renders.
    var aspect: CGFloat = 0.75 { didSet { needsLayout = true } }
    var current = false { didSet { if current != oldValue { style() } } }
    private let ring = Surface()
    private var over = false
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        ring.radius = 6
        ring.borderWidth = 2
        image.imageScaling = .scaleAxesIndependently
        image.wantsLayer = true
        if let layer = image.layer {
            layer.backgroundColor = NSColor.white.cgColor
            layer.shadowColor = NSColor.black.cgColor
            layer.shadowOpacity = 0.16
            layer.shadowRadius = 2.5
            layer.shadowOffset = CGSize(width: 0, height: -1)
            layer.masksToBounds = false
        }
        [ring, image, caption].forEach { addSubview($0) }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        style()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let room = NSRect(x: 8, y: 6, width: bounds.width - 16, height: bounds.height - 30)
        var size = NSSize(width: room.width, height: room.width / max(0.2, aspect))
        if size.height > room.height { size = NSSize(width: room.height * aspect, height: room.height) }
        let page = NSRect(x: (bounds.width - size.width) / 2, y: room.minY + (room.height - size.height) / 2,
                          width: size.width, height: size.height).integral
        image.frame = page
        ring.frame = page.insetBy(dx: -4, dy: -4)
        caption.frame = NSRect(x: 0, y: bounds.height - 20, width: bounds.width, height: 15)
    }

    private func style() {
        ring.border = current ? .ink : (over ? .ink(0.16, 0.24) : nil)
        caption.textColor = current ? .ink : .secondaryLabelColor
        caption.font = .monospacedDigitSystemFont(ofSize: 11, weight: current ? .semibold : .regular)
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
