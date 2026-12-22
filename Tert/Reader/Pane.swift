import AppKit
import PDFKit

/// One side of the reader: a PDF view, its fit-to-page logic and the zoom badge.
/// The reader keeps two panes and swaps documents in and out of them.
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
            let spot = view.document == nil ? nil : view.currentDestination
            view.insets = insets
            if bestFit { fitPage() }
            if let spot { view.go(to: spot) }
        }
    }
    private let badge = ZoomBadge()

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
    }
    required init?(coder: NSCoder) { fatalError() }

    func setGap(_ gap: CGFloat) {
        let half = gap / 2
        view.pageBreakMargins = .init(top: half, left: half, bottom: half, right: half)
    }
    override func layout() {
        super.layout()
        let resize = view.bounds.size != bounds.size
        view.frame = bounds
        let visibleMid = insets.top + (bounds.height - insets.top - insets.bottom) / 2
        let size = NSSize(width: 100, height: 48)
        let left = (bounds.midX - size.width / 2).rounded()
        let top = (visibleMid - size.height / 2).rounded()
        badge.frame = NSRect(origin: NSPoint(x: left, y: top), size: size)
        if resize && bestFit { fitPage() }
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
        if let dest = view.currentDestination, let page = dest.page, page.document === book.pdf {
            state.index = book.pdf.index(for: page)
            state.point = dest.point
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
            view.go(to: PDFDestination(page: page, at: point))
        } else {
            view.go(to: page)
        }
    }
}
