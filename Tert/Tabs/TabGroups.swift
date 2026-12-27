import Foundation

/// The named tab groups. Every window shares one list, so a group made in one window can be
/// opened from any other. A group is on screen in one window at a time: its tabs remember a
/// single reading position each.
final class TabGroups {
    /// Posted with the list when a group is added, removed or renamed.
    static let didChange = Notification.Name("Tert.TabGroupsDidChange")
    private(set) var all: [TabGroup] = []

    /// Adds a group. The session finds groups by name, so a taken name gets a number.
    func add(_ group: TabGroup) {
        let name = group.name ?? "Group"
        var unique = name
        var number = 2
        while !isFree(unique) {
            unique = "\(name) \(number)"
            number += 1
        }
        group.name = unique
        all.append(group)
        changed()
    }

    /// Adds the groups of a saved window. Returns each by the name it was saved under.
    func add(savedIn session: [String: Any]) -> [String: TabGroup] {
        var saved: [String: TabGroup] = [:]
        for group in TabGroup.named(in: session) {
            if let name = group.name { saved[name] = group }
            add(group)
        }
        return saved
    }

    func remove(_ group: TabGroup) {
        all.removeAll { $0 === group }
        changed()
    }

    func rename(_ group: TabGroup, to name: String) {
        group.name = name
        changed()
    }

    func isFree(_ name: String, except group: TabGroup? = nil) -> Bool {
        !all.contains { $0 !== group && $0.name?.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    private func changed() { NotificationCenter.default.post(name: Self.didChange, object: self) }
}
