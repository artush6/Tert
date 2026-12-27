import AppKit

/// The page number and zoom in the corner of the active pane. Under the pointer, or while a
/// page number is being typed, it opens to show the buttons for turning pages and zooming.
final class PageControl: NSView {
    override var isFlipped: Bool { true }

    let previous = Button("chevron.left", "Previous Page  ⌘[")
    let next = Button("chevron.right", "Next Page  ⌘]")
    let minus = Button("minus", "Zoom Out  ⌘−")
    let plus = Button("plus", "Zoom In  ⌘+")
    let scale = Button(nil, "Zoom and Fit")
    let number = NSTextField()
    private let total = label("", 12.5, color: .secondaryLabelColor)
    private let shape = Floating()
    private let rule = Surface()

    private(set) var isOpen = false
    /// It opened or closed.
    var openChanged: () -> Void = {}
    private var digits = 1
    private var closing: DispatchWorkItem?
    private var tracking: NSTrackingArea?
    private var buttons: [Button] { [previous, next, minus, plus] }

    override init(frame: NSRect) {
        super.init(frame: frame)
        rule.fill = .divider
        number.isBezeled = false
        number.drawsBackground = false
        number.alignment = .right
        number.focusRingType = .none
        number.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        number.textColor = .ink
        number.setAccessibilityLabel("Page number")
        total.alignment = .left
        total.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        previous.setIcon("chevron.left", size: 12, weight: .semibold)
        next.setIcon("chevron.right", size: 12, weight: .semibold)
        minus.setIcon("minus", size: 12, weight: .semibold)
        plus.setIcon("plus", size: 12, weight: .semibold)
        ([shape, rule, number, total, scale] + buttons).forEach { addSubview($0) }
        setOpen(false, animated: false)
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(page: Int, of count: Int, scale value: CGFloat) {
        if number.currentEditor() == nil { number.stringValue = "\(page)" }
        total.stringValue = "/ \(count)"
        scale.setTitle("\(Int((value * 100).rounded()))%", size: 12.5, weight: .regular, color: .secondaryLabelColor)
        let new = String(count).count
        guard new != digits else { return }
        digits = new
        // The reader places the view by its size.
        superview?.needsLayout = true
        setOpen(isOpen, animated: false)
    }

    /// The view keeps this size, so opening doesn't move it.
    var openSize: NSSize { PageControlLayout.size(digits: digits) }
    /// The visible shape, in the superview's coordinates.
    var shapeFrame: NSRect { convert(PageControlLayout(digits: digits, isOpen: isOpen).frames.shape, to: superview) }

    // MARK: Opening

    func setOpen(_ open: Bool, animated: Bool = true) {
        closing?.cancel()
        closing = nil
        let changed = isOpen != open
        isOpen = open
        let change = {
            func target<T: NSView>(_ view: T) -> T { animated ? view.animator() : view }
            let frames = PageControlLayout(digits: self.digits, isOpen: open).frames
            target(self.shape).frame = frames.shape
            target(self.rule).frame = frames.rule
            target(self.number).frame = frames.number
            target(self.total).frame = frames.total
            target(self.scale).frame = frames.scale
            for (button, frame) in [(self.previous, frames.previous), (self.next, frames.next),
                                    (self.minus, frames.minus), (self.plus, frames.plus)] {
                target(button).frame = frame
                target(button).alphaValue = open ? 1 : 0
            }
        }
        if animated { Motion.run(Motion.open, change) } else { change() }
        updateTrackingAreas()
        if changed { openChanged() }
    }

    /// Starts typing a page number, for Go → Go to Page.
    func editPage() {
        setOpen(true)
        number.selectText(nil)
    }

    /// Call when typing ends. The control closes unless the pointer is on it.
    func finishEditing() { closeSoon() }

    private var activeArea: NSRect {
        let margin = PageControlLayout.margin
        return PageControlLayout(digits: digits, isOpen: isOpen).frames.shape.insetBy(dx: -margin, dy: -margin)
    }

    private func closeSoon() {
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.number.currentEditor() == nil else { return }
            if let pointer = self.window?.mouseLocationOutsideOfEventStream,
               self.activeArea.contains(self.convert(pointer, from: nil)) { return }
            self.setOpen(false)
        }
        closing?.cancel()
        closing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.patience, execute: work)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: activeArea, options: [.activeInKeyWindow, .mouseEnteredAndExited], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) {
        closing?.cancel()
        closing = nil
        if !isOpen, alphaValue > 0.1 { setOpen(true) }
    }
    override func mouseExited(with event: NSEvent) { closeSoon() }

    /// Clicks beside the shape belong to the page. Hidden buttons must not take any.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard alphaValue > 0.1, !isHidden, let superview else { return nil }
        let frames = PageControlLayout(digits: digits, isOpen: isOpen).frames
        guard frames.shape.contains(convert(point, from: superview)) else { return nil }
        guard let target = super.hitTest(point) else { return self }
        if !isOpen, buttons.contains(where: { target.isDescendant(of: $0) }) { return self }
        return target
    }
    override func mouseDown(with event: NSEvent) { if !isOpen { setOpen(true) } }
}
