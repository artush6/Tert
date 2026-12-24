import AppKit

/// What is being dragged over the window.
enum DropPayload: Equatable {
    case files([URL])
    /// One of the current tab's own panes, by number.
    case pane(Int)
    /// A whole tab, possibly from another window, by its `id`.
    case tab(UUID)

    static let paneType = NSPasteboard.PasteboardType("local.tert.pane")
    static let tabType = NSPasteboard.PasteboardType("local.tert.tab")

    var fileCount: Int {
        if case .files(let urls) = self { return urls.count }
        return 0
    }
}
