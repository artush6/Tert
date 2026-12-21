import Foundation

/// Where one pane is in one document: layout, page, point on the page and zoom.
/// `zoom == nil` means "fit the page".
struct Position {
    let book: Book
    var style = ReadingLayout.vertical
    var index = 0
    var point: CGPoint?
    var zoom: CGFloat?
}

/// One tab: one or two panes, which side is active and how the split is shaped.
final class Tab {
    var views: [Position]
    var active = 0
    var sideBySide = true
    var fraction: CGFloat = 0.5
    init(_ book: Book) { views = [Position(book: book, style: Preferences.defaultLayout)] }
    var name: String {
        if views.count == 2 && views[0].book !== views[1].book {
            return views.map { $0.book.url.deletingPathExtension().lastPathComponent }.joined(separator: "  /  ")
        }
        return views[0].book.name
    }
}
