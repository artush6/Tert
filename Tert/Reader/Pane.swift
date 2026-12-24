import AppKit
import PDFKit

/// One part of the reader: a PDF view, its fit-to-page logic, the zoom badge and the buttons
/// for managing splits. The reader reuses its panes, swapping documents in and out of them.
final class Pane: Surface {
    let view = ReaderPDF()
    var style = ReadingLayout.vertical
    var bestFit = true
    var fitScale: CGFloat = 0
    /// Room for the floating controls. The reader sets this from the pane's frame.
    var insets = NSEdgeInsetsZero {
        didSet {
            guard insets.top != oldValue.top || insets.bottom != oldValue.bottom else { return }
            // Keep the reader on the same spot: changing insets would otherwise shift the pages.
            let spot = view.document == nil ? nil : view.spot
            view.insets = insets
            if bestFit { fitPage() }
            if let spot { view.restore(spot) }
            needsLayout = true
        }
    }
    private let badge = ZoomBadge()
    let controls = PaneControls()
    private var over = false
    private var tracking: NSTrackingArea?
    /// In a split, the pane's buttons show under the pointer.
    var isManaged = false { didSet { if isManaged != oldValue { showControls() } } }
    /// Marks the pane that the page and zoom controls act on.
    var isOutlined = false { didSet { layer?.borderWidth = isOutlined ? 2 : 0 } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        view.backgroundColor = .canvas
        view.displaysPageBreaks = true
        setGap(Preferences.pageGap)
        view.pageShadowsEnabled = true
        view.displaysAsBook = false
        view.minScaleFactor = ZoomCalculator.minimum
        view.maxScaleFactor = ZoomCalculator.maximum
        addSubview(view)
        addSubview(badge)
        addSubview(controls)
        // A layer's border draws above its subviews and, unlike a view, never takes clicks.
        wantsLayer = true
        layer?.borderColor = NSColor.dropEdge.cgColor
    }
    required init?(coder: NSCoder) { fatalError() }

    func setGap(_ gap: CGFloat) {
        let half = gap / 2
        view.pageBreakMargins = .init(top: half, left: half, bottom: half, right: half)
    }
    override func layout() {
        super.layout()
        let resize = view.bounds.size != bounds.size
        // PDFKit keeps the scroll offset when it changes size or zoom, which is another page by then.
        let spot = resize && !view.bounds.isEmpty ? view.spot : nil
        view.frame = bounds
        let visibleMid = insets.top + (bounds.height - insets.top - insets.bottom) / 2
        let size = NSSize(width: 100, height: 48)
        let left = (bounds.midX - size.width / 2).rounded()
        let top = (visibleMid - size.height / 2).rounded()
        badge.frame = NSRect(origin: NSPoint(x: left, y: top), size: size)
        let controlsLeft = bounds.width - PaneControls.size.width - 16
        controls.setFrameOrigin(NSPoint(x: max(4, controlsLeft), y: insets.top + 8))
        if resize && bestFit { fitPage() }
        if let spot { view.restore(spot) }
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { over = true; showControls() }
    override func mouseExited(with event: NSEvent) { over = false; showControls() }
    private func showControls() { controls.transition(to: isManaged && over ? 1 : 0) }

    /// A small picture of the pane, shown under the pointer while dragging it.
    func dragImage() -> NSImage {
        let scale = min(1, 200 / max(1, bounds.width, bounds.height))
        let size = NSSize(width: bounds.width * scale, height: bounds.height * scale)
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return NSImage(size: size) }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return NSImage(size: size, flipped: false) { frame in
            NSBezierPath(roundedRect: frame, xRadius: 8, yRadius: 8).addClip()
            return bitmap.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 0.85, respectFlipped: true, hints: nil)
        }
    }
    func showScale() { badge.show(view.scaleFactor) }

    func fitPage() {
        guard bounds.width > 0, let page = view.currentPage ?? view.document?.page(at: 0) else { return }
        let calculator = ZoomCalculator(viewport: bounds.size, page: page.bounds(for: view.displayBox).size,
                                        columns: style.columns)
        let gap = view.pageBreakMargins.top + view.pageBreakMargins.bottom
        fitScale = calculator.fitPage(header: insets.top, gap: gap)
        view.autoScales = false
        view.scaleFactor = fitScale
        bestFit = true
    }

    func fitWidth() {
        guard let page = view.currentPage else { return }
        let calculator = ZoomCalculator(viewport: view.bounds.size, page: page.bounds(for: view.displayBox).size,
                                        columns: style.columns)
        bestFit = false
        view.autoScales = false
        view.scaleFactor = calculator.fitWidth()
        showScale()
    }

    var pageIndex: Int {
        guard let page = view.currentPage, let doc = view.document else { return 0 }
        let index = doc.index(for: page)
        return index == NSNotFound ? 0 : index
    }
    func snapshot(_ book: Book) -> Position {
        var state = Position(book: book, style: style, index: pageIndex,
                             zoom: bestFit ? nil : view.scaleFactor)
        if let spot = view.spot, let page = spot.page, page.document === book.pdf {
            state.index = book.pdf.index(for: page)
            state.point = spot.point
        }
        return state
    }

    func display(_ state: Position) {
        let doc = state.book.pdf
        if view.document !== doc { view.document = doc }
        view.applyInsets()
        style = state.style
        view.displayMode = style.mode
        view.displaysAsBook = style == .book
        view.displayDirection = style == .horizontal ? .horizontal : .vertical
        bestFit = state.zoom == nil
        view.autoScales = false
        if let zoom = state.zoom { view.scaleFactor = zoom } else { fitPage() }
        view.layoutDocumentView()
        let lastPage = doc.pageCount - 1
        let index = min(max(0, state.index), lastPage)
        guard index >= 0, let page = doc.page(at: index) else { return }
        if let point = state.point {
            view.restore(PDFDestination(page: page, at: point))
        } else {
            view.go(to: page)
        }
    }
}
