import AppKit
import XCTest
@testable import Tert

/// Drags files through the overlay the way AppKit does, then checks what the reader opened.
@MainActor
final class ReaderDropTests: XCTestCase {
    private var folder: URL!
    private var window: NSWindow!
    private var reader: Reader!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        reader = Reader()
        // The drop points below assume that the pages start at the left edge.
        reader.wantsSidebar = false
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 760),
                          styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.contentViewController = reader
        window.setContentSize(NSSize(width: 1080, height: 760))
    }

    override func tearDown() async throws {
        window.contentViewController = nil
        try FileManager.default.removeItem(at: folder)
    }

    private func file(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try "Contents of \(name)".write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func openTabs(_ names: [String]) throws {
        reader.tabs = try names.map { Tab(try Importer.load(try file($0))) }
        reader.select(reader.tabs.last)
        window.contentView?.layoutSubtreeIfNeeded()
    }

    /// Moves a drag to a point in the reader, in top-left coordinates.
    private func drag(_ files: [URL], to point: NSPoint) -> StubDrag {
        let drag = StubDrag(files, window: window)
        drag.draggingLocation = reader.root.convert(point, to: nil)
        return drag
    }

    private func drop(_ files: [URL], at point: NSPoint) {
        let drag = drag(files, to: point)
        XCTAssertEqual(reader.drop.draggingEntered(drag), .copy)
        XCTAssertTrue(reader.drop.performDragOperation(drag))
        reader.drop.draggingEnded(drag)
        XCTAssertNil(reader.drop.current)
        let deadline = Date().addingTimeInterval(5)
        while reader.busy > 0, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertEqual(reader.busy, 0)
    }

    private var names: [[String]] { reader.tabs.map { $0.views.map(\.book.name) } }
    private var middle: NSPoint { NSPoint(x: reader.root.bounds.midX, y: reader.root.bounds.midY) }

    func testOverlayTakesDragsAbovePDFKitButLetsClicksThrough() throws {
        try openTabs(["a.txt"])
        XCTAssertTrue(reader.root.subviews.last === reader.drop)
        XCTAssertEqual(reader.drop.frame, reader.root.bounds)
        XCTAssertTrue(reader.drop.registeredDraggedTypes.contains(.fileURL))
        XCTAssertNil(reader.drop.hitTest(middle))
    }

    func testDropOnLibraryOpensEveryFileInOrder() throws {
        drop([try file("a.txt"), try file("b.txt")], at: middle)
        XCTAssertEqual(names, [["a.txt"], ["b.txt"]])
    }

    func testDropInTheMiddleOpensATab() throws {
        try openTabs(["a.txt"])
        drop([try file("b.txt")], at: middle)
        XCTAssertEqual(names, [["a.txt"], ["b.txt"]])
        XCTAssertTrue(reader.tab === reader.tabs[1])
    }

    func testDropOnEachEdgeSplitsThatWay() throws {
        let size = reader.root.bounds.size
        let cases: [(point: NSPoint, names: [String], sideBySide: Bool, active: Int)] = [
            (NSPoint(x: 20, y: size.height / 2), ["b.txt", "a.txt"], true, 0),
            (NSPoint(x: size.width - 20, y: size.height / 2), ["a.txt", "b.txt"], true, 1),
            (NSPoint(x: size.width / 2, y: 70), ["b.txt", "a.txt"], false, 0),
            (NSPoint(x: size.width / 2, y: size.height - 20), ["a.txt", "b.txt"], false, 1)
        ]
        for expected in cases {
            try openTabs(["a.txt"])
            drop([try file("b.txt")], at: expected.point)
            XCTAssertEqual(names, [expected.names])
            XCTAssertEqual(reader.tab?.arrangement, expected.sideBySide ? .columns(2) : .rows(2))
            XCTAssertEqual(reader.tab?.active, expected.active)
        }
    }

    func testDropOnASplitReplacesOnlyThatSide() throws {
        try openTabs(["a.txt"])
        reader.addPane(Position(book: try Importer.load(try file("b.txt"))))
        let left = reader.panes[0].convert(reader.panes[0].bounds, to: reader.root)
        drop([try file("c.txt")], at: NSPoint(x: left.midX, y: left.midY))
        XCTAssertEqual(names, [["c.txt", "b.txt"]])
        XCTAssertEqual(reader.tab?.active, 0)
    }

    private func center(_ side: Int) -> NSPoint {
        let frame = reader.panes[side].convert(reader.panes[side].bounds, to: reader.root)
        return NSPoint(x: frame.midX, y: frame.midY)
    }

    func testDropsOnPaneEdgesAddAThirdAndFourthDocument() throws {
        try openTabs(["a.txt"])
        let size = reader.root.bounds.size
        drop([try file("b.txt")], at: NSPoint(x: size.width - 20, y: size.height / 2))
        drop([try file("c.txt")], at: NSPoint(x: center(1).x, y: size.height - 20))
        drop([try file("d.txt")], at: NSPoint(x: center(0).x, y: size.height - 20))
        XCTAssertEqual(names, [["a.txt", "d.txt", "b.txt", "c.txt"]])
        XCTAssertEqual(reader.visiblePanes.map { $0.view.document === nil }, [false, false, false, false])
        let columns = Set(reader.visiblePanes.map(\.frame.minX))
        XCTAssertEqual(columns.count, 2, "Two columns of two")
    }

    private func dragPane(_ side: Int, to point: NSPoint) -> NSDragOperation {
        let drag = StubDrag([], window: window)
        drag.draggingPasteboard.declareTypes([DropPayload.paneType], owner: nil)
        drag.draggingSource = reader.panes[side]
        drag.draggingPasteboard.setString(String(side), forType: DropPayload.paneType)
        drag.draggingLocation = reader.root.convert(point, to: nil)
        let operation = reader.drop.draggingEntered(drag)
        if operation != [] { _ = reader.drop.performDragOperation(drag) }
        reader.drop.draggingEnded(drag)
        return operation
    }

    func testDraggingAPaneSwapsMovesAndDetachesIt() throws {
        try openTabs(["a.txt"])
        for name in ["b.txt", "c.txt"] { reader.addPane(Position(book: try Importer.load(try file(name)))) }
        XCTAssertEqual(names, [["a.txt", "b.txt", "c.txt"]])

        XCTAssertEqual(dragPane(0, to: center(0)), [], "A pane can't be dropped on itself")
        XCTAssertEqual(dragPane(0, to: center(2)), .move)
        XCTAssertEqual(names, [["c.txt", "b.txt", "a.txt"]])

        XCTAssertEqual(dragPane(0, to: NSPoint(x: center(2).x, y: reader.root.bounds.height - 10)), .move)
        XCTAssertEqual(names, [["b.txt", "a.txt", "c.txt"]])

        XCTAssertEqual(dragPane(1, to: reader.tabLine.convert(NSPoint(x: 2, y: 14), to: reader.root)), .move)
        XCTAssertEqual(names, [["a.txt"], ["b.txt", "c.txt"]])
    }

    func testDropBetweenTabsKeepsFilesTogetherThere() throws {
        try openTabs(["a.txt", "b.txt"])
        let gap = NSPoint(x: reader.tabFrames[0].maxX + 3, y: 14)
        drop([try file("c.txt"), try file("d.txt")], at: reader.tabLine.convert(gap, to: reader.root))
        XCTAssertEqual(names, [["a.txt"], ["c.txt"], ["d.txt"], ["b.txt"]])
    }

    func testMarkerShowsWhileOverTabsAndClearsWhenTheDragLeaves() throws {
        try openTabs(["a.txt", "b.txt"])
        let files = [try file("c.txt")]
        let overTabs = drag(files, to: reader.tabLine.convert(NSPoint(x: 4, y: 14), to: reader.root))
        XCTAssertEqual(reader.drop.draggingEntered(overTabs), .copy)
        XCTAssertFalse(reader.dropMarker.isHidden)
        reader.drop.draggingExited(overTabs)
        XCTAssertTrue(reader.dropMarker.isHidden)
        XCTAssertNil(reader.drop.current)
        XCTAssertEqual(names, [["a.txt"], ["b.txt"]])
    }

    func testFocusModeSplitsAndRevealsTheTabsNearTheTop() throws {
        try openTabs(["a.txt"])
        reader.toggleFocus()
        XCTAssertTrue(reader.hiddenBars)
        let drag = drag([try file("b.txt")], to: NSPoint(x: 20, y: 380))
        _ = reader.drop.draggingEntered(drag)
        XCTAssertEqual(reader.drop.current?.placement, .split(.left, of: 0))
        XCTAssertTrue(reader.hiddenBars)
        drag.draggingLocation = reader.root.convert(NSPoint(x: 540, y: 8), to: nil)
        _ = reader.drop.draggingUpdated(drag)
        XCTAssertFalse(reader.hiddenBars)
        reader.drop.draggingExited(drag)
    }

    func testUnsupportedFilesAreRefusedAndSkipped() throws {
        try openTabs(["a.txt"])
        let archive = try file("photos.zip")
        XCTAssertEqual(reader.drop.draggingEntered(drag([archive], to: middle)), [])
        XCTAssertNil(reader.drop.current)
        drop([archive, try file("b.txt")], at: middle)
        XCTAssertEqual(names, [["a.txt"], ["b.txt"]])
    }
}
