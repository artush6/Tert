import AppKit

/// The first place in the library: an empty page with a dashed edge that opens a file.
final class OpenCard: NSView {
    override var isFlipped: Bool { true }
    let button = Button(nil, "Open Files  ⌘O")
    private let plus = NSImageView()
    private let title = label("Open", 13, weight: .medium, color: .ink)
    private let hint = label("or drop a file", 12, color: .secondaryLabelColor)
    private let edge = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(edge)
        edge.lineWidth = 1
        edge.lineDashPattern = [4, 4]
        plus.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil)
        plus.symbolConfiguration = .init(pointSize: 17, weight: .light)
        plus.contentTintColor = .secondaryLabelColor
        title.alignment = .left
        hint.alignment = .left
        button.style = .clear
        button.bounces = false
        button.hovered = { [weak self] in self?.color(over: $0, fading: true) }
        [plus, title, hint, button].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func color(over: Bool, fading: Bool) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let fill = (over ? NSColor.hoverFill : .clear).cgColor
            if fading { Motion.animate(edge, "fillColor", from: edge.presentation()?.fillColor, to: fill, duration: Motion.hover) }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            edge.fillColor = fill
            edge.strokeColor = NSColor.ink(0.24, 0.3).cgColor
            CATransaction.commit()
        }
    }

    override func layout() {
        super.layout()
        let page = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - CoverLayout.titleHeight)
        button.frame = bounds
        plus.frame = NSRect(x: page.midX - 14, y: page.midY - 14, width: 28, height: 28)
        title.frame = NSRect(x: 0, y: page.maxY + 10, width: bounds.width, height: 17)
        hint.frame = NSRect(x: 0, y: page.maxY + 28, width: bounds.width, height: 16)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edge.frame = bounds
        edge.path = CGPath(roundedRect: page.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 4, cornerHeight: 4, transform: nil)
        CATransaction.commit()
        color(over: button.over, fading: false)
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        color(over: button.over, fading: false)
    }
}
