import Foundation

/// The documents that were opened, newest first, and the ones that are pinned.
///
/// Tert keeps its own list. The one macOS keeps for every app can come back empty, for example
/// after the app was replaced by a new version.
final class ReadingHistory {
    struct Entry: Equatable {
        let path: String
        /// Width over height of the first page. Nil until the document or its picture was read.
        var aspect: CGFloat?
        var url: URL { URL(fileURLWithPath: path) }
    }

    static let shared = ReadingHistory()
    static let didChange = Notification.Name("Tert.ReadingHistoryDidChange")
    /// An upright A4 page.
    static let usualAspect: CGFloat = 0.707
    private static let limit = 300
    private let store: UserDefaults
    private let entriesKey = "readingHistory"
    private let pinsKey = "pinnedFiles"

    init(store: UserDefaults = .standard) { self.store = store }

    private(set) var entries: [Entry] {
        get {
            let records = store.array(forKey: entriesKey) as? [[String: Any]] ?? []
            return records.compactMap { record in
                guard let path = record["path"] as? String else { return nil }
                return Entry(path: path, aspect: (record["aspect"] as? Double).map { CGFloat($0) })
            }
        }
        set {
            store.set(newValue.prefix(Self.limit).map { entry -> [String: Any] in
                var record: [String: Any] = ["path": entry.path]
                if let aspect = entry.aspect { record["aspect"] = Double(aspect) }
                return record
            }, forKey: entriesKey)
        }
    }

    private(set) var pins: [String] {
        get { store.stringArray(forKey: pinsKey) ?? [] }
        set { store.set(newValue, forKey: pinsKey) }
    }

    // MARK: Changing

    /// Puts a document at the top.
    func note(_ url: URL, aspect: CGFloat?) {
        let path = url.standardizedFileURL.path
        var list = entries
        let known = list.first { $0.path == path }
        list.removeAll { $0.path == path }
        list.insert(Entry(path: path, aspect: aspect ?? known?.aspect), at: 0)
        entries = list
        changed()
    }

    /// Remembers a page's shape without moving the document or telling anyone.
    func learn(aspect: CGFloat, of path: String) {
        var list = entries
        guard let index = list.firstIndex(where: { $0.path == path }) else { return }
        list[index].aspect = aspect
        entries = list
    }

    func remove(_ path: String) {
        entries.removeAll { $0.path == path }
        pins.removeAll { $0 == path }
        changed()
    }

    /// Pinned documents stay.
    func clear() {
        entries = entries.filter { pins.contains($0.path) }
        changed()
    }

    func togglePin(_ path: String) {
        if pins.contains(path) { pins.removeAll { $0 == path } } else { pins.insert(path, at: 0) }
        changed()
    }

    private func changed() { NotificationCenter.default.post(name: Self.didChange, object: self) }

    // MARK: First start

    /// Fills the list once, from what older versions left behind: the list macOS kept, the
    /// tabs of the last session and the pins.
    func adoptEarlierFiles(recent: [URL], session: [String: Any]) {
        guard store.object(forKey: entriesKey) == nil else { return }
        let candidates = recent.map(\.standardizedFileURL.path) + pins + Self.paths(in: session)
        var seen = Set<String>()
        entries = candidates
            .filter { !$0.hasPrefix(Bundle.main.bundlePath) && seen.insert($0).inserted }
            .map { Entry(path: $0, aspect: nil) }
    }

    /// Every file in a saved session: its tabs, its groups and its other windows.
    private static func paths(in session: [String: Any]) -> [String] {
        let tabs = session["tabs"] as? [[String: Any]] ?? []
        let nested = ["groups", "windows"].flatMap { session[$0] as? [[String: Any]] ?? [] }
        return tabs.flatMap { $0["paths"] as? [String] ?? [] } + nested.flatMap(paths)
    }
}
