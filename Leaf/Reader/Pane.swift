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
        view.minScaleFactor = 0.01
        view.maxScaleFactor = 12
        addSubview(view)
        addSubview(badge)
    }
    required init?(coder: NSCoder) { fatalError() }

    func setGap(_ gap: CGFloat) {
        let v = gap / 2
        view.pageBreakMargins = .init(top: v, left: v, bottom: v, right: v)
    }
    override func layout() {
        super.layout()
        let resize = view.bounds.size != bounds.size
        view.frame = bounds
        let visibleMid = insets.top + (bounds.height - insets.top - insets.bottom) / 2
        badge.frame = NSRect(x: (bounds.midX - 50).rounded(), y: (visibleMid - 24).rounded(), width: 100, height: 48)
        if resize && bestFit { fitPage() }
    }
    func showScale() { badge.show(view.scaleFactor) }

    /// Scales so a whole page (or spread) fits in the part of the pane not under the header.
    func fitPage() {
        guard let page = view.currentPage ?? view.document?.page(at: 0), bounds.width > 0 else { return }
        let box = page.bounds(for: view.displayBox)
        let count = style.columns
        let gap = view.pageBreakMargins.top * 2
        let height = bounds.height - insets.top - gap - 2
        fitScale = max(0.01, min(12, min((bounds.width - count * gap - 2) / (max(1, box.width) * count),
                                         height / max(1, box.height))))
        view.autoScales = false
        view.scaleFactor = fitScale
        bestFit = true
    }
    func fitWidth() {
        bestFit = false
        guard let page = view.currentPage else { return }
        var width = page.bounds(for: view.displayBox).width
        if style.columns == 2 { width = width * 2 + 20 }
        view.autoScales = false
        view.scaleFactor = max(0.01, (view.bounds.width - 28) / max(1, width))
        showScale()
    }

    var pageIndex: Int {
        guard let page = view.currentPage, let doc = view.document else { return 0 }
        let i = doc.index(for: page)
        return i == NSNotFound ? 0 : i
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
        if let page = doc.page(at: min(max(0, state.index), doc.pageCount - 1)) {
            if let point = state.point {
                view.go(to: PDFDestination(page: page, at: point))
            } else {
                view.go(to: page)
            }
        }
    }
}
