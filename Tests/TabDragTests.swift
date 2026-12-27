import AppKit
import XCTest
@testable import Tert

/// Drags tabs within a window, between windows and out of them.
@MainActor
final class TabDragTests: XCTestCase {
    private var windows: ReaderWindows!
    private var first: ReaderWindow!
    private var reader: Reader { first.reader }

    override func setUp() async throws {
        windows = ReaderWindows()
        first = windows.add()
        // The drop points below assume that the pages start at the left edge.
        first.reader.wantsSidebar = false
        first.window.contentView?.layoutSubtreeIfNeeded()
    }

    override func tearDown() async throws {
        for item in windows.all { item.window.orderOut(nil) }
        windows = nil
        first = nil
    }

    /// The names stand for separate documents. They all show the same sample.
    private func open(_ names: [String], in reader: Reader) throws {
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let pdf = try Importer.load(sample).pdf
        for name in names { reader.insert(Tab(Book(url: URL(fileURLWithPath: "/tmp/\(name)"), pdf: pdf))) }
    }

    private func names(_ reader: Reader) -> [[String]] {
        reader.tabs.map { $0.views.map { $0.book.url.lastPathComponent } }
    }

    /// `point` is in the target reader, from its top left.
    @discardableResult
    private func drag(_ tab: Tab, to target: Reader, at point: NSPoint) -> NSDragOperation {
        let drag = StubDrag([], window: target.root.window)
        drag.draggingPasteboard.declareTypes([DropPayload.tabType], owner: nil)
        drag.draggingPasteboard.setString(tab.id.uuidString, forType: DropPayload.tabType)
        drag.draggingLocation = target.root.convert(point, to: nil)
        let operation = target.drop.draggingEntered(drag)
        if operation != [] { XCTAssertTrue(target.drop.performDragOperation(drag)) }
        target.drop.draggingEnded(drag)
        return operation
    }

    private func rightEdge(of reader: Reader) -> NSPoint {
        NSPoint(x: reader.root.bounds.maxX - 20, y: reader.root.bounds.midY)
    }
    private func middle(of reader: Reader) -> NSPoint {
        NSPoint(x: reader.root.bounds.midX, y: reader.root.bounds.midY)
    }
    private func afterRunLoop() { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }

    // MARK: Within a window

    func testDroppingATabOnAPageEdgeSplitsAndRemovesTheTab() throws {
        try open(["a", "b", "c"], in: reader)
        XCTAssertEqual(drag(reader.tabs[0], to: reader, at: rightEdge(of: reader)), .move)
        XCTAssertEqual(names(reader), [["b"], ["c", "a"]])
        XCTAssertEqual(reader.tab?.active, 1)
        XCTAssertEqual(reader.tab?.arrangement, .columns(2))
    }

    func testASplitTabKeepsItsArrangementInsideAnother() throws {
        try open(["a", "b"], in: reader)
        reader.select(reader.tabs[0])
        reader.addPane(at: .bottom)
        reader.select(reader.tabs[1])
        drag(reader.tabs[0], to: reader, at: rightEdge(of: reader))
        XCTAssertEqual(names(reader), [["b", "a", "a"]])
        XCTAssertEqual(reader.tab?.arrangement, .split(sideBySide: true, fraction: 0.5, first: .pane, second: .rows(2)))
    }

    func testTabsThatWouldNeedMoreThanSixPanesAreNotSplit() throws {
        try open(["a", "b"], in: reader)
        reader.arrange(.columns(6))
        XCTAssertEqual(drag(reader.tabs[0], to: reader, at: NSPoint(x: 10, y: 400)), .move, "Swapping still works")
        XCTAssertEqual(names(reader), [["b"], ["a", "b", "b", "b", "b", "b"]])
    }

    func testDroppingTheShownTabOnItsPageAddsASecondView() throws {
        try open(["a"], in: reader)
        drag(reader.tabs[0], to: reader, at: rightEdge(of: reader))
        XCTAssertEqual(names(reader), [["a", "a"]])
    }

    func testDroppingInTheMiddleOfItsOwnWindowDoesNothing() throws {
        try open(["a", "b"], in: reader)
        XCTAssertEqual(drag(reader.tabs[0], to: reader, at: middle(of: reader)), [])
        XCTAssertEqual(names(reader), [["a"], ["b"]])
    }

    func testDraggingAlongTheStripReorders() throws {
        try open(["a", "b", "c"], in: reader)
        func strip(_ x: CGFloat) -> NSPoint { reader.tabLine.convert(NSPoint(x: x, y: 14), to: reader.root) }
        drag(reader.tabs[0], to: reader, at: strip(reader.tabFrames[2].maxX - 2))
        XCTAssertEqual(names(reader), [["b"], ["c"], ["a"]])
        drag(reader.tabs[2], to: reader, at: strip(2))
        XCTAssertEqual(names(reader), [["a"], ["b"], ["c"]])
        drag(reader.tabs[1], to: reader, at: strip(reader.tabFrames[1].midX + 4))
        XCTAssertEqual(names(reader), [["a"], ["b"], ["c"]])
    }

    // MARK: Between windows

    func testATabMovesToAnotherWindowAndTheEmptyOneCloses() throws {
        try open(["a", "b"], in: reader)
        let second = windows.add()
        try open(["c"], in: second.reader)
        drag(reader.tabs[1], to: second.reader, at: middle(of: second.reader))
        XCTAssertEqual(names(reader), [["a"]])
        XCTAssertEqual(names(second.reader), [["c"], ["b"]])

        drag(reader.tabs[0], to: second.reader, at: rightEdge(of: second.reader))
        XCTAssertEqual(names(second.reader), [["c"], ["b", "a"]])
        afterRunLoop()
        XCTAssertTrue(windows.all.count == 1 && windows.all[0] === second)
    }

    func testAPaneFromAnotherWindowIsRefused() throws {
        try open(["a"], in: reader)
        reader.addPane()
        let second = windows.add()
        try open(["b"], in: second.reader)
        second.reader.addPane()
        let drag = StubDrag([], window: second.window)
        drag.draggingSource = reader.panes[0]
        drag.draggingPasteboard.declareTypes([DropPayload.paneType], owner: nil)
        drag.draggingPasteboard.setString("0", forType: DropPayload.paneType)
        drag.draggingLocation = second.reader.root.convert(rightEdge(of: second.reader), to: nil)
        XCTAssertEqual(second.reader.drop.draggingEntered(drag), [])
    }

    // MARK: Out of a window

    private let outside = NSPoint(x: -20_000, y: -20_000)

    func testLettingGoOutsideOpensAWindowOnTheSamePage() throws {
        try open(["a", "b"], in: reader)
        reader.pdf.go(to: try XCTUnwrap(reader.pdf.document?.page(at: 2)))
        let title = try XCTUnwrap(reader.tabItems.last?.titles.first)
        title.finish(at: outside, landed: false, cancelled: false)
        XCTAssertEqual(windows.all.count, 2)
        XCTAssertEqual(names(reader), [["a"]])
        XCTAssertEqual(names(windows.all[1].reader), [["b"]])
        XCTAssertEqual(windows.all[1].reader.pane.pageIndex, 2)
    }

    func testEscapeAndLandedDropsOpenNoWindow() throws {
        try open(["a", "b"], in: reader)
        let title = try XCTUnwrap(reader.tabItems.last?.titles.first)
        title.finish(at: outside, landed: false, cancelled: true)
        title.finish(at: outside, landed: true, cancelled: false)
        XCTAssertEqual(windows.all.count, 1)
        XCTAssertEqual(names(reader), [["a"], ["b"]])
    }

    func testTheOnlyTabMovesItsWindowInstead() throws {
        try open(["a"], in: reader)
        try XCTUnwrap(reader.tabItems.last?.titles.first).finish(at: outside, landed: false, cancelled: false)
        XCTAssertEqual(windows.all.count, 1)
        XCTAssertEqual(names(reader), [["a"]])
    }

    func testAPaneLetGoOutsideOpensAWindow() throws {
        try open(["a"], in: reader)
        reader.addPane()
        reader.panes[1].controls.handle.finish(at: outside, landed: false, cancelled: false)
        XCTAssertEqual(windows.all.count, 2)
        XCTAssertEqual(names(reader), [["a"]])
        XCTAssertEqual(names(windows.all[1].reader), [["a"]])
    }
}
