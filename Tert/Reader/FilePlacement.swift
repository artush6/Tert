import Foundation

/// Where an opened file goes. Menus, the open panel and drag and drop all choose one of these.
enum FilePlacement: Equatable {
    /// A tab of its own. No index means after the last tab.
    case newTab(at: Int? = nil)
    /// In a new pane at the edge of another one. No side means the active pane.
    case split(SplitEdge, of: Int? = nil)
    /// Instead of the document in one pane.
    case replace(side: Int)
}
