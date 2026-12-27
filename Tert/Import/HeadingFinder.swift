import AppKit
import PDFKit

/// Finds the headings of a PDF that carries no outline, by the size of its text. Documents
/// exported from chat assistants, browsers and many editors come without one.
///
/// Reading text is slow and PDFKit's documents aren't made for several threads, so use this on
/// a background queue with a document of its own.
enum HeadingFinder {
    static let queue = DispatchQueue(label: "Tert.Headings", qos: .utility)

    struct Line: Equatable {
        let text: String
        /// Largest type size in the line, in points.
        let size: CGFloat
        let page: Int
        /// Upper edge on the page, in PDF coordinates.
        let top: CGFloat
    }

    /// Longer documents without an outline are mostly scans and exports nobody browses by chapter.
    private static let pageLimit = 600

    static func entries(of document: PDFDocument) -> [ContentsEntry] {
        let reading = Reading()
        for index in 0..<min(document.pageCount, pageLimit) {
            autoreleasepool {
                guard let page = document.page(at: index) else { return }
                read(page, index: index, into: reading)
            }
        }
        return entries(in: reading.lines, bodySize: reading.bodySize, pageCount: document.pageCount)
    }

    // MARK: Reading lines

    /// What the pages read so far contain.
    private final class Reading {
        var lines: [Line] = []
        /// How many characters each type size has.
        var characters: [CGFloat: Int] = [:]
        /// The size of most of the text.
        var bodySize: CGFloat { characters.max { $0.value < $1.value }?.key ?? 0 }
    }

    private static func read(_ page: PDFPage, index: Int, into reading: Reading) {
        guard let text = page.attributedString, text.length > 0 else { return }
        let string = text.string as NSString
        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: .byLines) { _, range, _, _ in
            guard range.length > 0 else { return }
            var sizes: [(range: NSRange, size: CGFloat)] = []
            text.enumerateAttribute(.font, in: range) { font, run, _ in
                guard let font = font as? NSFont else { return }
                let size = (font.pointSize * 5).rounded() / 5
                reading.characters[size, default: 0] += run.length
                sizes.append((run, size))
            }
            // Small labels can share a line with a heading. Superscripts and big symbols don't count.
            let candidates = sizes.filter { letters(in: string.substring(with: $0.range)) >= 3 }
            guard let size = candidates.map(\.size).max() else { return }
            let large = sizes.filter { $0.size >= size * 0.97 }.map(\.range)
            guard let first = large.first, let last = large.last else { return }
            let whole = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
            let title = string.substring(with: whole).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            let top = page.selection(for: whole)?.bounds(for: page).maxY ?? page.bounds(for: .cropBox).maxY
            reading.lines.append(Line(text: title, size: size, page: index, top: top))
        }
    }

    private static func letters(in text: String) -> Int { text.unicodeScalars.lazy.filter(CharacterSet.letters.contains).count }

    // MARK: Choosing headings

    static func entries(in lines: [Line], bodySize: CGFloat, pageCount: Int) -> [ContentsEntry] {
        guard bodySize > 0 else { return [] }
        let repeated = runningTitles(in: lines, pageCount: pageCount)
        // Introductions are often set slightly larger than the body, so a bit more is needed.
        let smallest = bodySize * 1.08
        var headings: [Line] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            var next = index + 1
            defer { index = next }
            guard !repeated.contains(pattern(line.text)) else { continue }
            if line.size < smallest {
                // A small label above a real heading only repeats what follows.
                let isLabel = lines[next...].prefix(1).contains { $0.page == line.page && $0.size >= smallest }
                if !isLabel, let title = numberedTitle(line.text) {
                    headings.append(Line(text: title, size: bodySize, page: line.page, top: line.top))
                }
                continue
            }
            // A long heading wraps. Many lines of one size are a paragraph in large type.
            var text = line.text
            while next < lines.count, lines[next].page == line.page, abs(lines[next].size - line.size) < 0.3,
                  numberedTitle(lines[next].text) == nil { text += " " + lines[next].text; next += 1 }
            guard next - index <= 3, isTitle(text) else { continue }
            headings.append(Line(text: text, size: line.size, page: line.page, top: line.top))
        }
        return leveled(headings, pageCount: pageCount)
    }

    private static func isTitle(_ text: String) -> Bool {
        guard text.count <= 120, let last = text.last, !",;".contains(last) else { return false }
        if last == ".", text.count > 60 { return false }
        // Formulas in large type are mostly symbols.
        return letters(in: text) >= max(3, text.count * 2 / 5)
    }

    /// Exercise sheets often set "Exercise 3" in the size of the text, only bolder. The text
    /// tends to continue on the same line, so only the number and a topic in brackets count.
    private static func numberedTitle(_ text: String) -> String? {
        let words = "exercice|exercise|chapitre|chapter|section|partie|part|probl[eè]me|problem|question|sujet|le[cç]on|lesson|lecture|aufgabe|kapitel|übung"
        let number = "(\\d{1,3}|[IVX]{1,5})\\b"
        guard let match = text.range(of: "^(\(words))\\s+\(number)", options: [.regularExpression, .caseInsensitive]) else { return nil }
        let rest = text[match.upperBound...].drop { " .:–—-/|".contains($0) }
        // "Exercise 3 shows that…" is a sentence about an exercise, not its heading.
        if rest.first?.isLowercase == true { return nil }
        guard let topic = rest.range(of: "^\\([^)]{3,40}\\)", options: .regularExpression) else { return String(text[match]) }
        return "\(text[match]) \(rest[topic])"
    }

    /// Page numbers differ, so compare without digits.
    private static func pattern(_ text: String) -> String { text.lowercased().filter { !$0.isNumber } }

    /// The titles at the top and bottom of every page.
    private static func runningTitles(in lines: [Line], pageCount: Int) -> Set<String> {
        var pages: [String: Set<Int>] = [:]
        var exact: [String: Set<String>] = [:]
        for line in lines {
            let key = pattern(line.text)
            pages[key, default: []].insert(line.page)
            exact[key, default: []].insert(line.text)
        }
        // "Exercise 1", "Exercise 2" also repeat, but not with the same number on every page.
        return Set(pages.filter { key, value in
            value.count >= 3 && value.count * 3 >= pageCount
                && (numberedTitle(exact[key]?.first ?? "") == nil || exact[key]?.count == 1)
        }.keys)
    }

    private static func leveled(_ headings: [Line], pageCount: Int) -> [ContentsEntry] {
        guard headings.count > 1 else { return [] }
        // Sizes that differ by a hair belong together.
        var sizes: [CGFloat] = []
        for size in Set(headings.map(\.size)).sorted(by: >) where sizes.last.map({ size < $0 * 0.96 }) ?? true { sizes.append(size) }
        func rank(_ size: CGFloat) -> Int { (sizes.lastIndex { size <= $0 + 0.001 }) ?? 0 }
        // A single largest line is the document's own title. Chapters stand beside it.
        let hasTitle = sizes.count > 1 && headings.filter { rank($0.size) == 0 }.count == 1
        let ranked = headings.map { (line: $0, level: max(0, rank($0.size) - (hasTitle ? 1 : 0))) }
        // Keep the levels that make a useful list. Slides can have a dozen large lines each.
        var kept = ranked.filter { $0.level == 0 }
        for level in 1...3 {
            let more = ranked.filter { $0.level <= level }
            guard more.count <= max(40, pageCount * 6) else { break }
            kept = more
        }
        return kept.map { ContentsEntry(title: $0.line.text, level: $0.level, page: $0.line.page, top: $0.line.top) }
    }
}
