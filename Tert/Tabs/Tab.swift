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

/// One tab: one or more panes, how they share the window and which one is active.
/// `views[n]` belongs to pane `n` of the arrangement, so change them together through
/// the methods below.
final class Tab {
    /// Names the tab while it is dragged. Not saved.
    let id = UUID()
    var views: [Position]
    var active = 0
    var arrangement = SplitArrangement.pane

    init(_ book: Book) { views = [Position(book: book, style: Preferences.defaultLayout)] }

    var isSplit: Bool { views.count > 1 }
    var canSplit: Bool { views.count < SplitArrangement.maximumPanes }
    var name: String {
        var books: [Book] = []
        for view in views where !books.contains(where: { $0 === view.book }) { books.append(view.book) }
        guard books.count > 1 else { return views[0].book.name }
        return books.map { $0.url.deletingPathExtension().lastPathComponent }.joined(separator: "  /  ")
    }

    /// The name without file extensions, for menus.
    var title: String {
        var titles: [String] = []
        for view in views where !titles.contains(view.book.title) { titles.append(view.book.title) }
        return titles.joined(separator: "  /  ")
    }

    /// Splits the pane at `side`. The new pane becomes the active one.
    func insert(_ position: Position, at edge: SplitEdge, of side: Int) {
        insert([position], arranged: .pane, active: 0, at: edge, of: side)
    }

    /// Splits the pane at `side` to make room for all of another tab's panes.
    func insert(_ other: Tab, at edge: SplitEdge, of side: Int) {
        insert(other.views, arranged: other.arrangement, active: other.active, at: edge, of: side)
    }

    private func insert(_ added: [Position], arranged: SplitArrangement, active addedActive: Int,
                        at edge: SplitEdge, of side: Int) {
        guard views.count + added.count <= SplitArrangement.maximumPanes, views.indices.contains(side) else { return }
        let index = edge.isFirst ? side : side + 1
        arrangement = arrangement.splitting(side, at: edge, adding: arranged)
        views.insert(contentsOf: added, at: index)
        active = index + addedActive
    }

    /// Closes one pane. The last one stays, because a tab always shows a document.
    func remove(_ side: Int) {
        guard isSplit, views.indices.contains(side) else { return }
        arrangement = arrangement.removing(side)
        views.remove(at: side)
        if active > side { active -= 1 }
        active = min(active, views.count - 1)
    }

    /// Moves a pane to the edge of another one.
    func move(_ side: Int, to edge: SplitEdge, of target: Int) {
        guard side != target, views.indices.contains(side), views.indices.contains(target) else { return }
        let position = views[side]
        remove(side)
        insert(position, at: edge, of: target > side ? target - 1 : target)
    }

    /// Two panes trade documents. The active document stays active in its new place.
    func swap(_ side: Int, with other: Int) {
        guard views.indices.contains(side), views.indices.contains(other) else { return }
        views.swapAt(side, other)
        if active == side { active = other } else if active == other { active = side }
    }

    /// Changes the layout. New panes start as another view of the active document.
    func arrange(_ new: SplitArrangement) {
        guard new.count >= views.count, new.count <= SplitArrangement.maximumPanes else { return }
        views += Array(repeating: views[active], count: new.count - views.count)
        arrangement = new
    }
}
