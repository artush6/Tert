import AppKit
import PDFKit
import XCTest
@testable import Tert

/// The marks at the right edge show the same places as the contents in the side bar.
@MainActor
final class PageMarksTests: XCTestCase {
    /// A collection of exercises: a title with sections on the first page, then one per page.
    private let exercises = [
        ContentsEntry(title: "Exercises", level: 0, page: 0, top: 700),
        ContentsEntry(title: "Second title", level: 0, page: 0, top: 650),
        ContentsEntry(title: "Answers", level: 1, page: 0, top: 600),
        ContentsEntry(title: "Summary", level: 1, page: 0, top: 400)
    ] + (1...22).map { ContentsEntry(title: "Exercise \($0)", level: 0, page: $0, top: 700) }

    private func makeBook(_ entries: [ContentsEntry], pageCount: Int) throws -> Book {
        let document = PDFDocument()
        for index in 0..<pageCount { document.insert(PDFPage(), at: index) }
        let root = PDFOutline()
        var chapter = root
        for entry in entries {
            let item = PDFOutline()
            item.label = entry.title
            item.destination = PDFDestination(page: try XCTUnwrap(document.page(at: entry.page)),
                                              at: NSPoint(x: 0, y: entry.top ?? 0))
            let parent = entry.level == 0 ? root : chapter
            parent.insertChild(item, at: parent.numberOfChildren)
            if entry.level == 0 { chapter = item }
        }
        document.outlineRoot = root
        return Book(url: URL(fileURLWithPath: "/Exercises.pdf"), pdf: document)
    }

    private func makeReader(height: CGFloat = 900) throws -> (NSWindow, Reader) {
        let reader = Reader()
        reader.wantsSidebar = true
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.contentViewController = reader
        window.setContentSize(NSSize(width: 1100, height: height))
        let tab = Tab(try makeBook(exercises, pageCount: 23))
        reader.tabs = [tab]
        reader.select(tab)
        reader.root.layoutSubtreeIfNeeded()
        settle()
        return (window, reader)
    }

    private func settle() { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }

    func testMarksAreTheContentsOfTheSideBar() throws {
        for height in [CGFloat(420), 760, 1400] {
            let (_, reader) = try makeReader(height: height)
            XCTAssertEqual(reader.sidebar.contents.entries, exercises)
            XCTAssertEqual(reader.pageMarks.stops, exercises, "Also in a window \(height) points tall")
        }
    }

    /// A point in the middle of a row, if it is inside the visible part of the list.
    private func middle(of index: Int, in marks: PageMarks) -> NSPoint {
        let list = marks.list
        return NSPoint(x: list.frame.midX, y: list.frame.minY + list.middle(of: list.rows[index]))
    }

    func testOnlyOneRowIsUnderThePointer() throws {
        let (_, reader) = try makeReader()
        let marks = reader.pageMarks
        marks.setOpen(true, animated: false)
        for index in [2, 9, 11] {
            marks.point(at: middle(of: index, in: marks))
            XCTAssertEqual(marks.list.rows.indices.filter { marks.list.rows[$0].isPointed }, [index])
        }
        marks.point(at: .zero)
        XCTAssertNil(marks.pointed)
        marks.point(at: middle(of: 4, in: marks))
        marks.setOpen(false, animated: false)
        XCTAssertFalse(marks.list.rows.contains(where: \.isPointed), "Closing leaves nothing highlighted")
    }

    func testALongListScrollsAndOpensAtTheCurrentPlace() throws {
        let (_, reader) = try makeReader(height: 600)
        let marks = reader.pageMarks, list = marks.list
        XCTAssertLessThan(list.bounds.height, list.openHeight)
        XCTAssertFalse(list.scroll(by: 100), "Closed marks don't scroll")
        marks.setOpen(true, animated: false)
        XCTAssertEqual(list.position, 0)
        XCTAssertTrue(list.scroll(by: 10_000))
        let last = list.rows.count - 1
        XCTAssertTrue(list.bounds.contains(NSPoint(x: 5, y: list.middle(of: list.rows[last]))))
        marks.point(at: middle(of: last, in: marks))
        XCTAssertTrue(marks.pointed === list.rows[last])
        XCTAssertFalse(list.scroll(by: 10), "It stops at the end")

        marks.pointed?.choose()
        settle()
        marks.setOpen(false, animated: false)
        marks.setOpen(true, animated: false)
        XCTAssertGreaterThan(list.position, 0, "Opens where the reader is")
    }

    func testBothListsMarkTheSamePlace() throws {
        let (_, reader) = try makeReader()
        let contents = reader.sidebar.contents, marks = reader.pageMarks
        // The last page can't scroll to the top, so what was clicked decides.
        for index in [5, 2, exercises.count - 1, exercises.count - 2] {
            marks.list.rows[index].choose()
            settle()
            XCTAssertEqual(contents.current, index)
            XCTAssertEqual(marks.list.rows.firstIndex(where: \.isCurrent), index)
        }
        reader.go(to: contents.entries[3])
        settle()
        XCTAssertEqual(marks.list.rows.firstIndex(where: \.isCurrent), 3)
    }

    /// Page edges reach the marks only when the page is wide enough, and the space between two
    /// pages passes behind them while scrolling.
    func testRowsKnowWhereThePaperIs() throws {
        let (_, reader) = try makeReader()
        let rows = reader.pageMarks.list.rows
        // The longest line starts 30 points before the row's right edge.
        XCTAssertTrue(rows.allSatisfy { row in row.paper.allSatisfy { $0.maxX < row.bounds.width - 30 } },
                      "A fitted page ends before the lines")

        reader.pane.fitWidth()
        reader.pdf.scaleFactor *= 1.5
        reader.go(to: exercises[2])
        settle()
        XCTAssertTrue(rows.allSatisfy { $0.paper == [$0.bounds] }, "A wide page lies behind every mark")

        // Bring the end of the first page to the middle of the pane, where the marks are.
        let page = try XCTUnwrap(reader.pdf.document?.page(at: 0))
        let halfPane = reader.pdf.bounds.height / 2 / reader.pdf.scaleFactor
        reader.pane.view.restore(PDFDestination(page: page, at: NSPoint(x: 300, y: halfPane)))
        settle()
        let heights = rows.map { row in row.paper.reduce(0) { $0 + $1.height } }
        XCTAssertEqual(heights.first, MarkList.rowHeight, "The first page is behind the first line")
        XCTAssertTrue(heights.contains(0), "The space between the pages is not paper")
        XCTAssertEqual(heights.last, MarkList.rowHeight, "The second page is behind the last line")
    }

    /// One line, half on paper and half on the dark canvas.
    func testLineIsDarkOnPaperAndLightBesideIt() throws {
        let row = MarkRow(exercises[0])
        row.appearance = NSAppearance(named: .darkAqua)
        row.isCurrent = true
        row.frame = NSRect(x: 0, y: 0, width: 100, height: 30)
        row.layoutSubtreeIfNeeded()
        // The current line is 22 points long and ends 8 points before the edge.
        let lineMiddle: CGFloat = 81
        row.paper = [NSRect(x: 0, y: 0, width: lineMiddle, height: 30)]

        let window = NSWindow(contentRect: row.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = row
        let bitmap = try XCTUnwrap(row.bitmapImageRepForCachingDisplay(in: row.bounds))
        row.cacheDisplay(in: row.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / row.bounds.width
        func brightness(_ x: CGFloat, _ y: CGFloat) throws -> CGFloat {
            let color = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))
            return try XCTUnwrap(color?.usingColorSpace(.sRGB)).brightnessComponent
        }
        XCTAssertLessThan(try brightness(75, 15.5), 0.3, "Dark on paper")
        XCTAssertGreaterThan(try brightness(75, 12.7), 0.9, "White around it, not the dark canvas")
        XCTAssertGreaterThan(try brightness(87, 15.5), 0.8, "Light on the dark canvas")
    }
}
