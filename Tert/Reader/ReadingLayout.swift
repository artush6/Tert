import PDFKit

/// The six ways a pane can lay out pages. Each maps onto a PDFKit display mode.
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
    /// Pages shown next to each other.
    var columns: CGFloat { [.spread, .book, .pairs].contains(self) ? 2 : 1 }
    /// For the small tiles of the layout menu. The raw values are stored and stay as they are.
    var shortTitle: String {
        switch self {
        case .vertical: return "Scroll Down"
        case .horizontal: return "Scroll Across"
        case .page: return "Single Page"
        case .spread: return "Two Pages"
        case .book: return "Book"
        case .pairs: return "Two, Scrolling"
        }
    }
    /// The SF Symbol for the layout button and the menu bar.
    var symbol: String {
        switch self {
        case .vertical: return "arrow.up.and.down.text.horizontal"
        case .horizontal: return "arrow.left.and.right.text.vertical"
        case .page: return "rectangle.portrait"
        case .spread: return "book"
        case .book: return "book.closed"
        case .pairs: return "book.pages"
        }
    }
}
