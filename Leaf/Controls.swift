import AppKit

extension NSColor {
    static func gray(_ light: CGFloat, _ dark: CGFloat) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ?
            NSColor(white: dark, alpha: 1) : NSColor(white: light, alpha: 1) }
    }
    static let canvas = gray(0.925, 0.105)
    static let paper = gray(0.978, 0.15)
    static let ink = gray(0.105, 0.95)
}

class Surface: NSView {
    override var isFlipped: Bool { true }
    var fill = NSColor.clear { didSet { needsDisplay = true } }
    var radius: CGFloat = 0
    var edge = false
    override func draw(_ dirtyRect: NSRect) {
        fill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        if edge {
            NSColor.separatorColor.setFill()
            NSRect(x: 0, y: bounds.maxY - 0.5, width: bounds.width, height: 0.5).fill()
        }
    }
}

final class Bar: Surface {
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { window?.performZoom(nil) }
        else { window?.performDrag(with: event) }
    }
}

class Button: NSButton {
    var invoke: () -> Void = {}
    var selected = false { didSet { needsDisplay = true } }
    var primary = false
    var over = false
    var context: (() -> NSMenu)?
    var tracking: NSTrackingArea?
    init(_ symbol: String?, _ tip: String, _ action: @escaping () -> Void = {}) {
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        title = ""
        toolTip = tip
        setAccessibilityLabel(tip)
        if let symbol { setIcon(symbol) }
        font = .systemFont(ofSize: 12, weight: .medium)
        invoke = action
        target = self
        self.action = #selector(run)
        focusRingType = .none
    }
    required init?(coder: NSCoder) { fatalError() }
    func setIcon(_ name: String, size: CGFloat = 14) {
        image = NSImage(systemSymbolName: name, accessibilityDescription: toolTip)?
            .withSymbolConfiguration(.init(pointSize: size, weight: .regular))
        imagePosition = .imageOnly
        contentTintColor = .ink
    }
    @objc func run() { invoke() }
    override func menu(for event: NSEvent) -> NSMenu? { context?() ?? super.menu(for: event) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { over = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { over = false; needsDisplay = true }
    override func draw(_ dirtyRect: NSRect) {
        let opacity: CGFloat = isHighlighted ? 0.14 : (selected ? 0.09 : (over && isEnabled ? 0.055 : 0))
        (primary ? NSColor.ink.withAlphaComponent(over ? 0.83 : 1) : NSColor.labelColor.withAlphaComponent(opacity)).setFill()
        let radius: CGFloat = primary ? 10 : 7
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        super.draw(dirtyRect)
    }
}

final class Command: NSMenuItem {
    var invoke: () -> Void = {}
    init(_ title: String, key: String = "", flags: NSEvent.ModifierFlags = .command,
         checked: Bool = false, action: @escaping () -> Void) {
        super.init(title: title, action: #selector(run), keyEquivalent: key)
        invoke = action
        target = self
        keyEquivalentModifierMask = flags
        state = checked ? .on : .off
    }
    required init(coder: NSCoder) { fatalError() }
    @objc func run() { invoke() }
}

extension NSMenu {
    func option(_ title: String, _ key: String = "", _ flags: NSEvent.ModifierFlags = .command,
                checked: Bool = false, action: @escaping () -> Void) {
        addItem(Command(title, key: key, flags: flags, checked: checked, action: action))
    }
    func show(_ button: NSView) {
        popUp(positioning: nil, at: NSPoint(x: 0, y: button.isFlipped ? button.bounds.height + 5 : -5), in: button)
    }
}

func label(_ title: String, _ size: CGFloat, color: NSColor = .labelColor) -> NSTextField {
    let v = NSTextField(labelWithString: title)
    v.font = .systemFont(ofSize: size)
    v.alignment = .center
    v.textColor = color
    v.lineBreakMode = .byTruncatingMiddle
    return v
}

final class Mark: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.ink.setFill()
        let t = NSAffineTransform()
        t.scaleX(by: bounds.width / 100, yBy: bounds.height / 100)
        t.concat()
        drawEmblem(ink: .ink, fold: .secondaryLabelColor)
    }
}

final class DropSurface: Surface {
    var accept: ([URL]) -> Void = { _ in }
    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty else { return false }
        accept(urls)
        return true
    }
}

final class TabViewport: Surface {
    var position: CGFloat = 0
    var line: NSView? { subviews.first }
    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
    }
    required init?(coder: NSCoder) { fatalError() }
    func reveal(_ rect: NSRect) {
        if rect.minX < position { position = rect.minX }
        if rect.maxX > position + bounds.width { position = rect.maxX - bounds.width }
        place()
    }
    func place() {
        position = min(max(0, (line?.frame.width ?? 0) - bounds.width), max(0, position))
        line?.setFrameOrigin(NSPoint(x: -position.rounded(), y: 0))
    }
    override func layout() { super.layout(); place() }
    override func scrollWheel(with event: NSEvent) {
        let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
        position -= delta * (event.hasPreciseScrollingDeltas ? 1 : 25)
        place()
    }
}

extension NSView {
    func transition(to alpha: CGFloat, duration: Double = 0.18) {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { alphaValue = alpha; return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = alpha
        }
    }
    func appear() {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
        alphaValue = 0.42
        transition(to: 1)
    }
}

final class FloatingTools: Surface {
    let controls = Surface()
    private let glass: NSView
    override init(frame: NSRect) {
        let inset = Surface()
        inset.addSubview(controls)
        if #available(macOS 26.0, *) {
            let effect = NSGlassEffectView()
            effect.style = .regular
            effect.cornerRadius = 21
            effect.contentView = inset
            glass = effect
        } else {
            let effect = NSVisualEffectView()
            effect.material = .popover
            effect.blendingMode = .withinWindow
            effect.state = .active
            effect.wantsLayer = true
            effect.layer?.cornerRadius = 21
            effect.layer?.masksToBounds = true
            effect.addSubview(inset)
            inset.autoresizingMask = [.width,.height]
            glass = effect
        }
        super.init(frame: frame)
        clipsToBounds = false
        addSubview(glass)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        glass.frame = bounds
        controls.frame = NSRect(x: 6,y: 3,width: 298,height: 36)
    }
}
