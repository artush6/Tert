import Foundation

/// The saved form, inside the session. It must stay property-list compatible.
/// A pane is an empty dictionary. A split names its direction, share and two halves.
extension SplitArrangement {
    var record: [String: Any] {
        guard case .split(let sideBySide, let fraction, let first, let second) = self else { return [:] }
        return ["sideBySide": sideBySide, "fraction": Double(fraction), "first": first.record, "second": second.record]
    }

    /// Nil if the record is damaged or holds more panes than Tert shows.
    init?(record: [String: Any]) {
        guard let result = Self.read(record, depth: 0), result.count <= Self.maximumPanes else { return nil }
        self = result
    }

    private static func read(_ record: [String: Any], depth: Int) -> SplitArrangement? {
        if record.isEmpty { return .pane }
        // No valid arrangement nests deeper than its number of panes.
        guard depth < maximumPanes, let sideBySide = record["sideBySide"] as? Bool,
              let first = (record["first"] as? [String: Any]).flatMap({ read($0, depth: depth + 1) }),
              let second = (record["second"] as? [String: Any]).flatMap({ read($0, depth: depth + 1) })
        else { return nil }
        let saved = record["fraction"] as? Double ?? 0.5
        let fraction = (0...1).contains(saved) ? saved : 0.5
        return .split(sideBySide: sideBySide, fraction: CGFloat(fraction), first: first, second: second)
    }
}
