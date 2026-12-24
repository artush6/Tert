import Foundation

/// The first group holds ordinary tabs. Each named group has its own tab order
/// and selection. All groups of a window share its live PDF views.
final class TabGroup {
    var name: String?
    var tabs: [Tab] = []
    var pending: [String: Any]?
    var loading = false
    weak var selected: Tab?

    init(name: String? = nil) {
        self.name = name
    }

    var tabCount: String {
        let unopened = pending?["tabs"] as? [[String: Any]] ?? []
        let count = tabs.count + unopened.count
        return count == 1 ? "1 Tab" : "\(count) Tabs"
    }
    var isEmpty: Bool { tabs.isEmpty && (pending?["tabs"] as? [Any] ?? []).isEmpty }
    var title: String { name ?? tabCount }
    var selection: Tab? {
        if let selected, tabs.contains(where: { $0 === selected }) { return selected }
        return tabs.last
    }
}
