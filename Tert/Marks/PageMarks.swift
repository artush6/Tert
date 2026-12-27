import AppKit
import PDFKit

/// Short lines at the right edge of the active pane, one for each stop in the document.
/// Under the pointer they open into a list with a picture of the page, to click and go there.
///
/// The view always has its open size and lets clicks through where it shows nothing.
final class PageMarks: NSView {
    static let width: CGFloat = 420
    /// Space above and below the open list, which keeps it off the page control and pane buttons.
    private static let reserved: CGFloat = 130
    private static let listWidth: CGFloat = 264
    private static let closedWidth: CGFloat = 44
    private static let margin: CGFloat = 10
    private static let padding = Shape.panelPadding
    override var isFlipped: Bool { true }

    var choose: (ContentsEntry) -> Void = { _ in }
    /// The list opened or closed.
    var openChanged: () -> Void = {}
    private(set) var stops: [ContentsEntry] = []
    private(set) var isOpen = false
    /// Room for a scroll bar that is always visible.
    var trailingInset: CGFloat = 0 { didSet { if trailingInset != oldValue { needsLayout = true } } }

    /// The pages behind the marks, measured from the bottom right corner. The marks share that
    /// corner with their pane, so this stays right while either of them is resized.
    var paper: [NSRect] = [] { didSet { if paper != oldValue { placePaper() } } }

    let list = MarkList()
    private let card = Floating()
    private let preview = PagePreview()
    /// The row under the pointer. Kept here and not in the rows, so there is never more than one.
    private(set) weak var pointed: MarkRow? {
        didSet {
            guard pointed !== oldValue else { return }
            oldValue?.isPointed = false
            pointed?.isPointed = true
        }
    }
    private weak var document: PDFDocument?
    private var closing: DispatchWorkItem?
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        card.cornerRadius = Shape.panelCorner
        card.alphaValue = 0
        [preview, card, list].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// How many pages get a mark in a document without contents.
    static func pageLimit(forHeight height: CGFloat) -> Int {
        max(0, min(20, Int((height - reserved) / MarkList.rowHeight)))
    }

    /// Returns whether the marks changed.
    func show(_ new: [ContentsEntry], of document: PDFDocument?) -> Bool {
        guard new != stops || document !== self.document else { return false }
        self.document = document
        stops = new
        list.show(new) { [weak self] in self?.choose($0) }
        setOpen(false, animated: false)
        needsLayout = true
        return true
    }

    func follow(held: ContentsEntry?, page: Int, height: CGFloat) {
        let current = DocumentContents.current(in: stops, held: held, page: page, height: height)
        for (index, row) in list.rows.enumerated() { row.isCurrent = index == current }
    }

    // MARK: Opening

    /// Where the pointer opens the list, or keeps it open.
    private var activeArea: NSRect {
        if isOpen { return cardFrame.insetBy(dx: -12, dy: -12) }
        let height = list.closedHeight + 24
        return NSRect(x: bounds.width - trailingInset - Self.closedWidth, y: (bounds.height - height) / 2,
                      width: Self.closedWidth, height: height)
    }

    private var cardFrame: NSRect {
        let height = min(list.openHeight, max(0, bounds.height - Self.reserved)) + 2 * Self.padding
        return NSRect(x: bounds.width - trailingInset - Self.margin - Self.listWidth, y: ((bounds.height - height) / 2).rounded(),
                      width: Self.listWidth, height: height)
    }

    func setOpen(_ open: Bool, animated: Bool = true) {
        closing?.cancel()
        closing = nil
        let changed = isOpen != open
        isOpen = open
        if !open {
            pointed = nil
            preview.hide()
        }
        let change = {
            self.list.setOpen(open, animated: animated)
            (animated ? self.card.animator() : self.card).alphaValue = open ? 1 : 0
        }
        if animated { Motion.run(Motion.open, change) } else { change() }
        updateTrackingAreas()
        if changed { openChanged() }
    }

    override func layout() {
        super.layout()
        card.frame = cardFrame
        var inside = cardFrame.insetBy(dx: Self.padding, dy: Self.padding)
        inside.size.width += MarkList.closedShift
        list.frame = inside
        placePaper()
        updateTrackingAreas()
    }

    private func placePaper() {
        let corner = NSPoint(x: bounds.maxX - list.frame.minX, y: bounds.maxY - list.frame.minY)
        list.paper = paper.map { $0.offsetBy(dx: corner.x, dy: corner.y) }
    }

    /// Only the lines or the open list take clicks. The rest belongs to the page below.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard alphaValue > 0.1, !isHidden, let superview else { return nil }
        let local = convert(point, from: superview)
        guard activeArea.contains(local) else { return nil }
        return list.row(at: convert(local, to: list)) ?? self
    }
    override func mouseDown(with event: NSEvent) { if !isOpen { setOpen(true) } }
    override func scrollWheel(with event: NSEvent) {
        guard isOpen else { return super.scrollWheel(with: event) }
        let distance = event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : MarkList.rowHeight)
        guard list.scroll(by: -distance) else { return }
        // Other rows are now under a pointer that didn't move.
        point(at: convert(event.locationInWindow, from: nil))
    }

    // MARK: Pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let options: NSTrackingArea.Options = [.activeInKeyWindow, .mouseEnteredAndExited, .mouseMoved]
        let area = NSTrackingArea(rect: activeArea, options: options, owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) {
        closing?.cancel()
        closing = nil
        if !isOpen, alphaValue > 0.1 { setOpen(true) }
        point(at: convert(event.locationInWindow, from: nil))
    }
    override func mouseMoved(with event: NSEvent) { point(at: convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) {
        pointed = nil
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if let pointer = self.window?.mouseLocationOutsideOfEventStream,
               self.activeArea.contains(self.convert(pointer, from: nil)) { return }
            self.setOpen(false)
        }
        closing?.cancel()
        closing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.patience, execute: work)
    }

    /// Highlights the row at a point of this view and shows its page.
    func point(at point: NSPoint) {
        let row = list.row(at: convert(point, to: list))
        let isSame = row === pointed
        pointed = row
        guard let row, let page = document?.page(at: row.entry.page) else { return }
        let middle = list.frame.minY + list.middle(of: row)
        if isSame, middle == previewMiddle { return }
        previewMiddle = middle
        preview.show(page, at: NSPoint(x: cardFrame.minX - 10, y: middle), within: bounds)
    }
    private var previewMiddle: CGFloat?
}
