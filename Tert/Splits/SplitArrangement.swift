import Foundation

/// How a tab's panes share the window. Each split divides one area in two, and either half
/// can be split again, so any mix of columns and rows is possible.
///
/// Panes are numbered left to right and top to bottom through the tree. Pane 2 shows
/// `Tab.views[2]`, so adding or removing a pane must change both. `Tab` does that.
indirect enum SplitArrangement: Equatable {
    case pane
    /// `fraction` is the first half's share: the left one, or the top one.
    case split(sideBySide: Bool, fraction: CGFloat, first: SplitArrangement, second: SplitArrangement)

    /// Each pane is a live PDF view. More than six are too small to read and cost memory.
    static let maximumPanes = 6

    static func columns(_ count: Int) -> SplitArrangement { line(count, sideBySide: true) }
    static func rows(_ count: Int) -> SplitArrangement { line(count, sideBySide: false) }

    private static func line(_ count: Int, sideBySide: Bool) -> SplitArrangement {
        guard count > 1 else { return .pane }
        return .split(sideBySide: sideBySide, fraction: 1 / CGFloat(count), first: .pane,
                      second: line(count - 1, sideBySide: sideBySide))
    }

    var count: Int {
        guard case .split(_, _, let first, let second) = self else { return 1 }
        return first.count + second.count
    }

    // MARK: Changing

    /// Divides one pane in two. If all panes had equal shares, they still do afterwards.
    /// The new half can already be divided itself.
    func splitting(_ pane: Int, at edge: SplitEdge, adding new: SplitArrangement = .pane) -> SplitArrangement {
        let divided = SplitArrangement.split(sideBySide: edge.sideBySide, fraction: 0.5,
                                             first: edge.isFirst ? new : .pane, second: edge.isFirst ? .pane : new)
        let result = replacing(pane, with: divided)
        return self == evened() ? result.evened() : result
    }

    /// Gives a pane's room to its neighbor. The last pane stays.
    func removing(_ pane: Int) -> SplitArrangement {
        let result = collapsing(pane)
        return self == evened() ? result.evened() : result
    }

    /// Equal columns across and equal rows down.
    func evened() -> SplitArrangement {
        guard case .split(let sideBySide, _, let first, let second) = self else { return self }
        let firstShare = CGFloat(first.lines(sideBySide: sideBySide))
        let secondShare = CGFloat(second.lines(sideBySide: sideBySide))
        return .split(sideBySide: sideBySide, fraction: firstShare / (firstShare + secondShare),
                      first: first.evened(), second: second.evened())
    }

    /// `path` walks from the outermost split to the one to change: 0 for first, 1 for second.
    func settingFraction(_ fraction: CGFloat, at path: [Int]) -> SplitArrangement {
        guard case .split(let sideBySide, let old, let first, let second) = self else { return self }
        guard let step = path.first else {
            return .split(sideBySide: sideBySide, fraction: fraction, first: first, second: second)
        }
        let rest = Array(path.dropFirst())
        return .split(sideBySide: sideBySide, fraction: old,
                      first: step == 0 ? first.settingFraction(fraction, at: rest) : first,
                      second: step == 1 ? second.settingFraction(fraction, at: rest) : second)
    }

    /// The number of columns, or rows, needed to draw this part.
    private func lines(sideBySide: Bool) -> Int {
        guard case .split(let direction, _, let first, let second) = self else { return 1 }
        let counts = (first.lines(sideBySide: sideBySide), second.lines(sideBySide: sideBySide))
        return direction == sideBySide ? counts.0 + counts.1 : max(counts.0, counts.1)
    }

    private func replacing(_ pane: Int, with new: SplitArrangement) -> SplitArrangement {
        guard case .split(let sideBySide, let fraction, let first, let second) = self else {
            return pane == 0 ? new : self
        }
        return .split(sideBySide: sideBySide, fraction: fraction,
                      first: pane < first.count ? first.replacing(pane, with: new) : first,
                      second: pane < first.count ? second : second.replacing(pane - first.count, with: new))
    }

    private func collapsing(_ pane: Int) -> SplitArrangement {
        guard case .split(let sideBySide, let fraction, let first, let second) = self else { return self }
        if pane < first.count {
            guard first.count > 1 else { return second }
            return .split(sideBySide: sideBySide, fraction: fraction, first: first.collapsing(pane), second: second)
        }
        guard second.count > 1 else { return first }
        return .split(sideBySide: sideBySide, fraction: fraction, first: first,
                      second: second.collapsing(pane - first.count))
    }
}
