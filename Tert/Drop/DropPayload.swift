import Foundation

/// What is being dragged over the window.
enum DropPayload: Equatable {
    case files([URL])
    /// One of the current tab's own panes, by number.
    case pane(Int)

    var fileCount: Int {
        if case .files(let urls) = self { return urls.count }
        return 0
    }
}
