import Foundation

/// Turns an arrangement into frames, in flipped coordinates (top-left origin).
extension SplitArrangement {
    struct Divider: Equatable {
        /// Which split this divides. See `settingFraction(_:at:)`.
        let path: [Int]
        let frame: CGRect
        /// The whole area the split divides.
        let area: CGRect
        let sideBySide: Bool
        /// The fractions that keep every pane on both sides usable.
        let limits: ClosedRange<CGFloat>
    }

    static let dividerWidth: CGFloat = 1
    static let minimumPane = CGSize(width: 185, height: 135)

    func measure(in area: CGRect) -> (panes: [CGRect], dividers: [Divider]) {
        measure(in: area, path: [])
    }

    private func measure(in area: CGRect, path: [Int]) -> (panes: [CGRect], dividers: [Divider]) {
        guard case .split(let sideBySide, let fraction, let first, let second) = self else { return ([area], []) }
        let length = max(0, (sideBySide ? area.width : area.height) - Self.dividerWidth)
        let limits = Self.limits(length: length, first: first.minimumLength(sideBySide: sideBySide),
                                 second: second.minimumLength(sideBySide: sideBySide))
        let share = min(max(fraction, limits.lowerBound), limits.upperBound)
        let firstLength = (length * share).rounded()

        let edge: CGRectEdge = sideBySide ? .minXEdge : .minYEdge
        let (firstArea, rest) = area.divided(atDistance: firstLength, from: edge)
        let (line, secondArea) = rest.divided(atDistance: Self.dividerWidth, from: edge)
        let before = first.measure(in: firstArea, path: path + [0])
        let after = second.measure(in: secondArea, path: path + [1])
        let divider = Divider(path: path, frame: line, area: area, sideBySide: sideBySide, limits: limits)
        return (before.panes + after.panes, [divider] + before.dividers + after.dividers)
    }

    /// In a window too small for every minimum, let the panes shrink in proportion.
    private static func limits(length: CGFloat, first: CGFloat, second: CGFloat) -> ClosedRange<CGFloat> {
        guard length > 0, first + second <= length else { return 0...1 }
        // Rounding can put the upper limit just below the lower one when the fit is exact.
        let lower = first / length
        return lower...max(lower, 1 - second / length)
    }

    private func minimumLength(sideBySide: Bool) -> CGFloat {
        guard case .split(let direction, _, let first, let second) = self else {
            return sideBySide ? Self.minimumPane.width : Self.minimumPane.height
        }
        let lengths = (first.minimumLength(sideBySide: sideBySide), second.minimumLength(sideBySide: sideBySide))
        return direction == sideBySide ? lengths.0 + Self.dividerWidth + lengths.1 : max(lengths.0, lengths.1)
    }
}
