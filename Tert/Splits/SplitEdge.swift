import Foundation

/// The side of a pane where another one is added.
enum SplitEdge {
    case left, right, top, bottom
    var sideBySide: Bool { self == .left || self == .right }
    /// The added pane comes first in reading order: on the left, or above.
    var isFirst: Bool { self == .left || self == .top }
}
