import PDFKit

/// One line of a document's table of contents.
struct ContentsEntry: Equatable {
    let title: String
    /// 0 for chapters, 1 for their sections and so on.
    let level: Int
    let page: Int
    /// Height of the heading on its page in PDF coordinates, where larger is higher up.
    /// Nil means the top of the page.
    var top: CGFloat?
}

/// Reads the outline a PDF carries and finds the entry being read.
enum DocumentContents {
    /// Some reference books list tens of thousands of entries. Nobody scrolls through those.
    private static let limit = 5000

    static func entries(of document: PDFDocument) -> [ContentsEntry] {
        guard let root = document.outlineRoot else { return [] }
        var entries: [ContentsEntry] = []
        func collect(_ parent: PDFOutline, level: Int) {
            for index in 0..<parent.numberOfChildren {
                guard entries.count < limit, let item = parent.child(at: index) else { return }
                if let entry = entry(for: item, level: level, in: document) { entries.append(entry) }
                collect(item, level: level + 1)
            }
        }
        collect(root, level: 0)
        return entries
    }

    private static func entry(for item: PDFOutline, level: Int, in document: PDFDocument) -> ContentsEntry? {
        let title = (item.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let destination = item.destination ?? (item.action as? PDFActionGoTo)?.destination
        guard !title.isEmpty, let destination, let page = destination.page else { return nil }
        let index = document.index(for: page)
        guard index != NSNotFound else { return nil }
        let height = destination.point.y
        let isSpecified = height < CGFloat(kPDFDestinationUnspecifiedValue)
        return ContentsEntry(title: title, level: level, page: index, top: isSpecified ? height : nil)
    }

    /// The last entry that starts at or above a height on a page.
    /// Nil before the first entry, such as on a cover.
    static func current(in entries: [ContentsEntry], page: Int, height: CGFloat) -> Int? {
        entries.lastIndex { entry in
            if entry.page != page { return entry.page < page }
            guard let top = entry.top else { return true }
            return top >= height
        }
    }

    /// The entry someone chose counts as current for as long as it is held. A list that leaves
    /// it out marks the one before it.
    static func current(in entries: [ContentsEntry], held: ContentsEntry?, page: Int, height: CGFloat) -> Int? {
        guard let held else { return current(in: entries, page: page, height: height) }
        return entries.firstIndex(of: held)
            ?? current(in: entries, page: held.page, height: held.top ?? .greatestFiniteMagnitude)
    }
}
