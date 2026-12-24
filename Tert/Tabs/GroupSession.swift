import Foundation

extension TabGroup {
    /// The named groups of a saved window. Their tabs open on first use.
    static func named(in session: [String: Any]) -> [TabGroup] {
        let records = session["groups"] as? [[String: Any]] ?? []
        return records.compactMap { record in
            guard let name = record["name"] as? String else { return nil }
            let group = TabGroup(name: name)
            group.pending = record
            return group
        }
    }

    /// Include unopened tabs even if the user quits while the group is loading.
    var session: [String: Any] {
        let saved = pending?["tabs"] as? [[String: Any]] ?? []
        let entries = saved + tabs.map(GroupSession.entry)
        var selectedIndex = pending?["selected"] as? Int ?? -1
        if let selection, let index = tabs.firstIndex(where: { $0 === selection }) {
            selectedIndex = saved.count + index
        }
        var result: [String: Any] = ["tabs": entries, "selected": selectedIndex]
        result["name"] = name
        return result
    }
}

/// Values in this dictionary must remain property-list compatible. A zero zoom
/// means fit page. Missing zoom values in older sessions have the same meaning.
enum GroupSession {
    static func entry(_ tab: Tab) -> [String: Any] {
        // Older versions show at most two panes and read only this direction and share.
        var sideBySide = true
        var fraction: CGFloat = 0.5
        if case .split(let direction, let share, _, _) = tab.arrangement {
            sideBySide = direction
            fraction = share
        }
        return [
            "paths": tab.views.map { $0.book.url.path },
            "pages": tab.views.map(\.index),
            "styles": tab.views.map { $0.style.rawValue },
            "zooms": tab.views.map { Double($0.zoom ?? 0) },
            "active": tab.active,
            "sideBySide": sideBySide,
            "fraction": Double(fraction),
            "arrangement": tab.arrangement.record
        ]
    }

    /// Called on the serial import queue. Reuse an existing PDF for repeated paths.
    static func restore(_ record: [String: Any], reusing openBooks: [Book]) -> TabGroup {
        var books: [String: Book] = [:]
        for book in openBooks { books[book.url.path] = book }
        func load(_ path: String) -> Book? {
            if let book = books[path] { return book }
            guard FileManager.default.fileExists(atPath: path),
                  let book = try? Importer.load(URL(fileURLWithPath: path)),
                  !book.pdf.isLocked else { return nil }
            books[path] = book
            return book
        }

        let restored = TabGroup()
        let entries = record["tabs"] as? [[String: Any]] ?? []
        let selected = record["selected"] as? Int
        for (index, entry) in entries.enumerated() {
            guard let tab = restoreTab(entry, load: load) else { continue }
            restored.tabs.append(tab)
            if index == selected { restored.selected = tab }
        }
        return restored
    }

    private static func restoreTab(_ entry: [String: Any], load: (String) -> Book?) -> Tab? {
        let paths = entry["paths"] as? [String] ?? []
        let pages = entry["pages"] as? [Int] ?? []
        let styles = entry["styles"] as? [String] ?? []
        let zooms = entry["zooms"] as? [Double] ?? []

        // Use the original side index even when a missing file collapses the split.
        var positions: [Position] = []
        var arrangement = restoreArrangement(entry, count: min(paths.count, SplitArrangement.maximumPanes))
        var active = entry["active"] as? Int ?? 0
        for (side, path) in paths.prefix(SplitArrangement.maximumPanes).enumerated() {
            guard let book = load(path) else {
                // The panes restored so far keep their numbers, so this one's is their count.
                arrangement = arrangement.removing(positions.count)
                if active > positions.count { active -= 1 }
                continue
            }
            var position = Position(book: book)
            if pages.indices.contains(side) { position.index = pages[side] }
            if styles.indices.contains(side) { position.style = ReadingLayout(rawValue: styles[side]) ?? .vertical }
            if zooms.indices.contains(side), zooms[side] > 0 { position.zoom = CGFloat(zooms[side]) }
            positions.append(position)
        }
        guard let first = positions.first else { return nil }
        let tab = Tab(first.book)
        tab.views = positions
        tab.active = min(max(0, active), positions.count - 1)
        tab.arrangement = arrangement
        return tab
    }

    /// Sessions from before more than two panes only hold a direction and a share.
    private static func restoreArrangement(_ entry: [String: Any], count: Int) -> SplitArrangement {
        if let record = entry["arrangement"] as? [String: Any], let saved = SplitArrangement(record: record),
           saved.count == count {
            return saved
        }
        guard count == 2 else { return .columns(count) }
        return .split(sideBySide: entry["sideBySide"] as? Bool ?? true,
                      fraction: CGFloat(entry["fraction"] as? Double ?? 0.5), first: .pane, second: .pane)
    }
}
