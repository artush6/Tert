import PDFKit
import XCTest
@testable import Tert

final class DocumentContentsTests: XCTestCase {
    private let entries = [
        ContentsEntry(title: "One", level: 0, page: 1, top: nil),
        ContentsEntry(title: "One, second part", level: 1, page: 1, top: 400),
        ContentsEntry(title: "Two", level: 0, page: 4, top: 700)
    ]

    func testReadsTheOutlineInOrderWithLevelsAndHeights() throws {
        let document = PDFDocument()
        for index in 0..<3 { document.insert(PDFPage(), at: index) }
        let root = PDFOutline()
        func add(_ title: String, page: Int, y: CGFloat, to parent: PDFOutline) throws -> PDFOutline {
            let item = PDFOutline()
            item.label = title
            item.destination = PDFDestination(page: try XCTUnwrap(document.page(at: page)), at: NSPoint(x: 0, y: y))
            parent.insertChild(item, at: parent.numberOfChildren)
            return item
        }
        let first = try add("First", page: 0, y: 700, to: root)
        _ = try add("Inside", page: 1, y: 300, to: first)
        _ = try add("  ", page: 1, y: 200, to: root)
        _ = try add("Last", page: 2, y: CGFloat(kPDFDestinationUnspecifiedValue), to: root)
        document.outlineRoot = root

        XCTAssertEqual(DocumentContents.entries(of: document), [
            ContentsEntry(title: "First", level: 0, page: 0, top: 700),
            ContentsEntry(title: "Inside", level: 1, page: 1, top: 300),
            ContentsEntry(title: "Last", level: 0, page: 2, top: nil)
        ])
    }

    func testFindsTheEntryBeingRead() {
        XCTAssertNil(DocumentContents.current(in: entries, page: 0, height: 500), "The cover comes before every chapter")
        XCTAssertEqual(DocumentContents.current(in: entries, page: 1, height: 600), 0)
        XCTAssertEqual(DocumentContents.current(in: entries, page: 1, height: 400), 1)
        XCTAssertEqual(DocumentContents.current(in: entries, page: 3, height: 700), 1)
        XCTAssertEqual(DocumentContents.current(in: entries, page: 4, height: 750), 1)
        XCTAssertEqual(DocumentContents.current(in: entries, page: 9, height: 10), 2)
    }

    func testAChosenEntryStaysCurrent() {
        let last = entries[2]
        XCTAssertEqual(DocumentContents.current(in: entries, held: last, page: 1, height: 600), 2)
        XCTAssertEqual(DocumentContents.current(in: entries, held: nil, page: 1, height: 600), 0)
        // A shorter list that leaves out the chosen section marks its chapter.
        let chapters = entries.filter { $0.level == 0 }
        XCTAssertEqual(DocumentContents.current(in: chapters, held: entries[1], page: 9, height: 0), 0)
    }

    func testMarksAreTheContentsHoweverManyPagesThereAre() {
        for pageCount in [1, 5, 300] {
            XCTAssertEqual(PageStops.make(pageCount: pageCount, contents: entries, pageLimit: 12), entries)
        }
        XCTAssertTrue(PageStops.make(pageCount: 5, contents: entries, pageLimit: 0).isEmpty, "No room for marks")
    }

    func testDocumentsWithoutContentsGetPages() {
        XCTAssertEqual(PageStops.make(pageCount: 3, contents: [], pageLimit: 12).map(\.title), ["Page 1", "Page 2", "Page 3"])
        XCTAssertEqual(PageStops.make(pageCount: 300, contents: [], pageLimit: 4).map(\.page), [0, 100, 199, 299])
        XCTAssertTrue(PageStops.make(pageCount: 1, contents: [], pageLimit: 12).isEmpty)
    }

    func testLongContentsLoseTheirDeepestLevelsFirst() {
        let chapters = (0..<10).map { ContentsEntry(title: "Chapter \($0)", level: 0, page: $0 * 10) }
        let book = chapters.flatMap { chapter in
            [chapter] + (1...5).map { ContentsEntry(title: "Section", level: 1, page: chapter.page + $0) }
        }
        XCTAssertEqual(PageStops.make(pageCount: 100, contents: book, pageLimit: 12), chapters)
        // Everything under one entry with the book's title, and too many chapters below it.
        let title = ContentsEntry(title: "Book", level: 0, page: 0)
        let many = (1...100).map { ContentsEntry(title: "Chapter \($0)", level: 1, page: $0) }
        let stops = PageStops.make(pageCount: 300, contents: [title] + many, pageLimit: 12)
        XCTAssertEqual(stops.count, PageStops.maximum)
        XCTAssertEqual(stops.first, title)
        XCTAssertEqual(stops.last, many.last)
        XCTAssertFalse(stops.contains { $0.title.hasPrefix("Page") })
    }
}
