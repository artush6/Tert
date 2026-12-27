import Foundation

/// Chooses which places in a document get a mark at the edge of the pages.
enum PageStops {
    /// Closed marks share a short strip. With more of them the lines would run together.
    static let maximum = 40

    /// The same contents the side bar lists. A document without contents gets a mark for each
    /// page, or for evenly spread pages when there are more than `pageLimit`.
    static func make(pageCount: Int, contents: [ContentsEntry], pageLimit: Int) -> [ContentsEntry] {
        guard pageLimit > 1 else { return [] }
        if contents.count > 1 { return shortened(contents) }
        guard pageCount > 1 else { return [] }
        return spread(Array(0..<pageCount), over: min(pageLimit, maximum)).map { page in
            ContentsEntry(title: "Page \(page + 1)", level: 0, page: page)
        }
    }

    /// Leaves out the deepest levels until the rest fits. If even the chapters are too many,
    /// some of them stand for the others. The side bar still lists everything.
    private static func shortened(_ contents: [ContentsEntry]) -> [ContentsEntry] {
        if contents.count <= maximum { return contents }
        var fewest = contents
        for deepest in Set(contents.map(\.level)).sorted(by: >) {
            let kept = contents.filter { $0.level <= deepest }
            // Some documents put everything under a single entry with their title.
            guard kept.count > 1 else { break }
            if kept.count <= maximum { return kept }
            fewest = kept
        }
        return spread(fewest, over: maximum)
    }

    /// The first, the last and evenly spread items between them.
    private static func spread<Item>(_ items: [Item], over count: Int) -> [Item] {
        guard items.count > count else { return items }
        let step = Double(items.count - 1) / Double(count - 1)
        return (0..<count).map { items[Int((Double($0) * step).rounded())] }
    }
}
