import Foundation

/// One place a dragged file can land: what happens there and how the overlay shows it.
struct DropTarget: Equatable {
    /// The label in the middle of the highlight, such as "Split Right".
    struct Hint: Equatable {
        let title: String
        let symbol: String
    }

    let placement: FilePlacement
    /// The highlight, in the overlay's coordinates.
    let frame: CGRect
    let radius: CGFloat
    /// Nil where the highlighted controls already explain the drop.
    let hint: Hint?
}
