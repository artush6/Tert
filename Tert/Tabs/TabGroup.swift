import Foundation

/// Tabs that belong together, with their order and selection. Every window has a group of its
/// own for ordinary tabs. The named groups are in `TabGroups`, which all windows share.
final class TabGroup {
    var name: String?
    var tabs: [Tab] = []
    var pending: [String: Any]?
    var loading = false
    weak var selected: Tab?

    init(name: String? = nil) {
        self.name = name
    }

    /// Includes tabs that haven't been read from the last session yet.
    var count: Int { tabs.count + (pending?["tabs"] as? [Any] ?? []).count }
    var isEmpty: Bool { count == 0 }
    var title: String { name ?? "Ungrouped" }
    var selection: Tab? {
        if let selected, tabs.contains(where: { $0 === selected }) { return selected }
        return tabs.last
    }
}
