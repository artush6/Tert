import AppKit
import PDFKit

enum ReadingLayout: String, CaseIterable {
    case vertical = "Vertical Scroll"
    case horizontal = "Horizontal Scroll"
    case page = "Single Page"
    case spread = "Two Pages"
    case book = "Book with Cover"
    case pairs = "Two Pages, Continuous"

    var mode: PDFDisplayMode {
        switch self {
        case .vertical, .horizontal: return .singlePageContinuous
        case .page: return .singlePage
        case .spread, .book: return .twoUp
        case .pairs: return .twoUpContinuous
        }
    }
}

struct Position {
    let book: Book
    var style = ReadingLayout.vertical
    var index = 0
    var point: CGPoint?
    var zoom: CGFloat?
}

final class Tab {
    var views: [Position]
    var active = 0
    var sideBySide = true
    var fraction: CGFloat = 0.5
    init(_ book: Book) { views = [Position(book: book)] }
    var name: String {
        if views.count == 2 && views[0].book !== views[1].book {
            return views.map { $0.book.url.deletingPathExtension().lastPathComponent }.joined(separator: "  /  ")
        }
        return views[0].book.name
    }
}

final class ReaderPDF: PDFView {
    override func scrollWheel(with event: NSEvent) {
        // A regular vertical mouse wheel should also work in sideways mode.
        if displayDirection == .horizontal, abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX),
           let scroll = documentView?.enclosingScrollView, scroll.documentVisibleRect.height >= (documentView?.bounds.height ?? 0) - 2 {
            var origin = scroll.contentView.bounds.origin
            origin.x -= event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 34)
            scroll.contentView.scroll(to: origin)
            scroll.reflectScrolledClipView(scroll.contentView)
        } else {
            super.scrollWheel(with: event)
        }
    }
}

final class Pane: Surface {
    let view = ReaderPDF()
    var style = ReadingLayout.vertical
    var bestFit = true
    var fitScale: CGFloat = 0
    private let badge = Surface()
    private let percentage = label("", 21, color: .white)
    private var fade: DispatchWorkItem?
    override init(frame: NSRect) {
        super.init(frame: frame)
        view.backgroundColor = .canvas
        view.displaysPageBreaks = true
        setGap(CGFloat(UserDefaults.standard.object(forKey: "pageGap") as? Double ?? 24))
        view.pageShadowsEnabled = false
        view.displaysAsBook = false
        view.minScaleFactor = 0.01
        view.maxScaleFactor = 12
        addSubview(view)
        badge.radius = 15
        badge.fill = .black.withAlphaComponent(0.78)
        badge.alphaValue = 0
        percentage.font = .monospacedDigitSystemFont(ofSize: 21, weight: .medium)
        badge.addSubview(percentage)
        addSubview(badge)
    }
    required init?(coder: NSCoder) { fatalError() }
    func setGap(_ gap: CGFloat) {
        let v = gap/2
        view.pageBreakMargins = .init(top: v, left: v, bottom: v, right: v)
    }
    override func layout() {
        super.layout()
        let resize = view.bounds.size != bounds.size
        view.frame = bounds
        badge.frame = NSRect(x: bounds.midX-52, y: bounds.midY-28,width: 104,height: 56)
        percentage.frame = NSRect(x: 0,y: 14,width: 104,height: 29)
        if resize && bestFit { fitPage() }
    }
    func showScale() {
        fade?.cancel()
        percentage.stringValue = "\(Int((view.scaleFactor*100).rounded()))%"
        badge.transition(to: 1, duration: 0.1)
        let work = DispatchWorkItem { [weak self] in self?.badge.transition(to: 0,duration: 0.23) }
        fade = work
        DispatchQueue.main.asyncAfter(deadline: .now()+0.75,execute: work)
    }
    func fitPage() {
        guard let page = view.currentPage ?? view.document?.page(at: 0), bounds.width > 0 else { return }
        bestFit = true
        let box = page.bounds(for: view.displayBox)
        let count: CGFloat = [.book,.pairs,.spread].contains(style) ? 2 : 1
        let gap = view.pageBreakMargins.top*2
        fitScale = max(0.01, min(12, min((bounds.width-count*gap-2)/(max(1,box.width)*count),
                                       (bounds.height-gap-2)/max(1,box.height))))
        view.autoScales = false
        view.scaleFactor = fitScale
        bestFit = true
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
        style = state.style
        view.displayMode = style.mode
        view.displaysAsBook = style == .book
        view.displayDirection = style == .horizontal ? .horizontal : .vertical
        bestFit = state.zoom == nil
        view.autoScales = false
        if let zoom = state.zoom { view.scaleFactor = zoom } else { fitPage() }
        view.layoutDocumentView()
        if let page = doc.page(at: min(max(0,state.index),doc.pageCount-1)) {
            if let point = state.point {
                view.go(to: PDFDestination(page: page, at: point))
            } else {
                view.go(to: page)
            }
        }
    }
    func fitWidth() {
        bestFit = false
        guard let page = view.currentPage else { return }
        var width = page.bounds(for: view.displayBox).width
        if [.book,.pairs,.spread].contains(style) { width = width*2 + 20 }
        view.autoScales = false
        view.scaleFactor = max(0.01, (view.bounds.width - 28) / max(1,width))
    }
}
