import AppKit
import PDFKit
import XCTest
@testable import Tert

/// The side bar, page control, page marks and menus on a real reader.
@MainActor
final class ReaderControlsTests: XCTestCase {
    private var savedSidebar = true

    override func setUp() async throws { savedSidebar = Preferences.sidebarOpen }
    override func tearDown() async throws { Preferences.sidebarOpen = savedSidebar }

    private func makeReader(width: CGFloat = 1100) throws -> (NSWindow, Reader) {
        let reader = Reader()
        reader.wantsSidebar = true
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.contentViewController = reader
        window.setContentSize(NSSize(width: width, height: 760))
        let url = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let tab = Tab(try Importer.load(url))
        reader.tabs = [tab]
        reader.select(tab)
        reader.root.layoutSubtreeIfNeeded()
        return (window, reader)
    }

    /// A document with two chapters, the second in the middle of page 3.
    private func bookWithContents() throws -> Book {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let document = try XCTUnwrap(PDFDocument(url: url))
        let root = PDFOutline()
        for (index, place) in [(0, CGFloat(700)), (2, CGFloat(300))].enumerated() {
            let item = PDFOutline()
            item.label = "Chapter \(index + 1)"
            item.destination = PDFDestination(page: try XCTUnwrap(document.page(at: place.0)), at: NSPoint(x: 0, y: place.1))
            root.insertChild(item, at: index)
        }
        document.outlineRoot = root
        return Book(url: URL(fileURLWithPath: "/Chapters.pdf"), pdf: document)
    }

    private func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }

    func testSidebarOpensByItselfOnlyWhenTheWindowHasRoom() throws {
        let (window, reader) = try makeReader()
        XCTAssertFalse(reader.sidebar.isHidden)
        XCTAssertEqual(reader.split.frame.minX, reader.sidebar.frame.maxX)
        window.setContentSize(NSSize(width: 700, height: 700))
        reader.root.layoutSubtreeIfNeeded()
        XCTAssertTrue(reader.sidebar.isHidden)
        XCTAssertEqual(reader.split.frame.minX, 0)

        reader.toggleSidebar()
        reader.root.layoutSubtreeIfNeeded()
        XCTAssertFalse(reader.sidebar.isHidden, "The button works in a narrow window too")
        XCTAssertTrue(reader.showPages.selected)

        window.setContentSize(NSSize(width: 1100, height: 700))
        reader.root.layoutSubtreeIfNeeded()
        XCTAssertFalse(reader.sidebar.isHidden)
        window.setContentSize(NSSize(width: 700, height: 700))
        reader.root.layoutSubtreeIfNeeded()
        XCTAssertTrue(reader.sidebar.isHidden)
    }

    func testSidebarShowsThumbnailsForADocumentWithoutContents() throws {
        let (_, reader) = try makeReader()
        let plain = try XCTUnwrap(PDFDocument(data: try XCTUnwrap(reader.pdf.document?.dataRepresentation())))
        plain.outlineRoot = nil
        let tab = Tab(Book(url: URL(fileURLWithPath: "/Plain.pdf"), pdf: plain))
        reader.tabs.append(tab)
        reader.select(tab)
        XCTAssertEqual(reader.sidebar.section, .thumbnails)

        let chapters = Tab(try bookWithContents())
        reader.tabs.append(chapters)
        reader.select(chapters)
        XCTAssertEqual(reader.sidebar.section, .contents)
        XCTAssertEqual(reader.sidebar.contents.entries.map(\.title), ["Chapter 1", "Chapter 2"])
    }

    func testHeadingsFoundLaterReplaceTheThumbnails() throws {
        let (window, reader) = try makeReader()
        let book = try HeadingFinderTests.exportedNotes()
        XCTAssertTrue(book.contents.isEmpty)
        let tab = Tab(book)
        reader.tabs = [tab]
        reader.select(tab)
        XCTAssertEqual(reader.sidebar.section, .thumbnails)
        let deadline = Date().addingTimeInterval(5)
        while reader.sidebar.section == .thumbnails, Date() < deadline { settle() }
        XCTAssertEqual(reader.sidebar.section, .contents)
        reader.root.layoutSubtreeIfNeeded()
        XCTAssertTrue(reader.pageMarks.stops.contains { $0.title == "Second chapter" })
        settle()
        XCTAssertEqual(reader.sidebar.contents.current, 0, "The title below the page's edge counts as reached")
        let current = reader.pageMarks.list.rows.filter(\.isCurrent)
        XCTAssertEqual(current.map(\.entry.title), ["Lecture notes"], "New marks show where you are")
        window.orderOut(nil)
    }

    func testAnEntryPutsItsHeadingBelowTheHeaderAndIsMarked() throws {
        let (_, reader) = try makeReader()
        let tab = Tab(try bookWithContents())
        reader.tabs = [tab]
        reader.select(tab)
        reader.pdf.scaleFactor = 1.2
        settle()
        XCTAssertEqual(reader.sidebar.contents.current, 0)
        reader.go(to: reader.sidebar.contents.entries[1])
        settle()
        let page = try XCTUnwrap(reader.pdf.document?.page(at: 2))
        let heading = reader.pdf.convert(NSPoint(x: 0, y: 300), from: page)
        let distance = reader.pdf.bounds.maxY - heading.y - reader.pane.insets.top
        XCTAssertEqual(distance, 14, accuracy: 6)
        XCTAssertEqual(reader.sidebar.contents.current, 1)
    }

    func testPageControlAndMarksFollowTheActivePane() throws {
        let (_, reader) = try makeReader()
        reader.arrange(.columns(2))
        reader.root.layoutSubtreeIfNeeded()
        for side in [0, 1, 0] {
            reader.activate(side)
            reader.root.layoutSubtreeIfNeeded()
            let pane = reader.panes[side].convert(reader.panes[side].bounds, to: reader.root)
            XCTAssertEqual(reader.pageControl.shapeFrame.maxX, pane.maxX - 16, accuracy: 1)
            XCTAssertEqual(reader.pageMarks.frame.maxX, pane.maxX, accuracy: 1)
        }
    }

    func testClosedPageControlTakesNoClicksForItsHiddenButtons() throws {
        let (_, reader) = try makeReader()
        let control = reader.pageControl
        func target(_ button: NSView) -> NSView? {
            let middle = button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: reader.root.superview)
            return reader.root.hitTest(middle)
        }
        control.setOpen(false, animated: false)
        XCTAssertFalse(target(control.plus) === control.plus)
        // Beside the small shape a click belongs to the page.
        let beside = NSPoint(x: control.shapeFrame.minX - 30, y: control.shapeFrame.midY)
        let hit = try XCTUnwrap(reader.root.hitTest(reader.root.convert(beside, to: reader.root.superview)))
        XCTAssertTrue(hit.isDescendant(of: reader.pane))
        control.setOpen(true, animated: false)
        XCTAssertTrue(target(control.plus) === control.plus)
    }

    private func pointer(_ type: NSEvent.EventType, in window: NSWindow) throws -> NSEvent {
        try XCTUnwrap(NSEvent.enterExitEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0,
                                             windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, trackingNumber: 0, userData: nil))
    }

    func testPageControlOpensUnderThePointerAndClosesAShortWhileAfter() throws {
        let (window, reader) = try makeReader()
        // Away from the real pointer, which the control checks before it closes.
        window.setFrameOrigin(NSPoint(x: -9000, y: -9000))
        let control = reader.pageControl
        let area = try XCTUnwrap(control.trackingAreas.first).rect
        XCTAssertTrue(area.contains(control.convert(control.shapeFrame, from: reader.root)))

        control.mouseEntered(with: try pointer(.mouseEntered, in: window))
        XCTAssertTrue(control.isOpen)
        control.mouseExited(with: try pointer(.mouseExited, in: window))
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertTrue(control.isOpen, "Coming straight back must not find it closed")
        control.mouseEntered(with: try pointer(.mouseEntered, in: window))
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        XCTAssertTrue(control.isOpen)
        control.mouseExited(with: try pointer(.mouseExited, in: window))
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        XCTAssertFalse(control.isOpen)

        reader.editPage()
        control.mouseExited(with: try pointer(.mouseExited, in: window))
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        XCTAssertTrue(control.isOpen, "Stays open while a page number is being typed")
        control.number.stringValue = "3"
        reader.jump()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        XCTAssertFalse(control.isOpen)
        XCTAssertEqual(reader.pane.pageIndex, 2)
    }

    func testMarksOpenUnderThePointerAndGoToAPage() throws {
        let (window, reader) = try makeReader()
        window.setFrameOrigin(NSPoint(x: -9000, y: -9000))
        let marks = reader.pageMarks
        XCTAssertEqual(marks.stops.count, 4)
        marks.mouseEntered(with: try pointer(.mouseEntered, in: window))
        XCTAssertTrue(marks.isOpen)
        let rows = marks.list.rows
        rows[2].choose()
        settle()
        XCTAssertEqual(reader.pane.pageIndex, 2)
        XCTAssertEqual(rows.firstIndex(where: \.isCurrent), 2)
        marks.mouseExited(with: try pointer(.mouseExited, in: window))
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertFalse(marks.isOpen)
    }

    func testFocusModeHidesThePageToolsUntilThePointerIsNear() throws {
        let (_, reader) = try makeReader()
        reader.toggleFocus()
        reader.root.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(reader.pageControl.alphaValue, 0, accuracy: 0.01)
        XCTAssertEqual(reader.pageMarks.alphaValue, 0, accuracy: 0.01)
        let control = reader.pageControl.shapeFrame
        reader.hover(NSPoint(x: control.midX, y: control.midY))
        XCTAssertTrue(reader.isNearPageControl)
        XCTAssertTrue(reader.hiddenBars, "Only the top edge brings the header back")
        reader.hover(NSPoint(x: reader.root.bounds.midX, y: 4))
        XCTAssertFalse(reader.hiddenBars)
        XCTAssertFalse(reader.isNearPageControl)
    }

    func testMenusStayInsideTheWindow() throws {
        let (_, reader) = try makeReader()
        func check(_ message: String) throws {
            reader.root.layoutSubtreeIfNeeded()
            let panel = try XCTUnwrap(reader.openMenu?.panel, message)
            XCTAssertTrue(reader.root.bounds.contains(panel.frame), message)
        }
        reader.pageControl.scale.invoke()
        try check("Zoom opens upward")
        XCTAssertLessThan(try XCTUnwrap(reader.openMenu?.panel).frame.maxY, reader.pageControl.shapeFrame.minY + 8)
        let corner = reader.root.convert(NSPoint(x: reader.root.bounds.maxX - 4, y: reader.root.bounds.maxY - 4), to: nil)
        reader.openMenu(at: corner, width: 240) { panel in (0..<60).forEach { panel.addRow("Row \($0)") {} } }
        try check("A long menu scrolls")
        reader.closeMenu()
    }

    func testMenusOpenUnderTheirButtonAndCloseFromOutside() throws {
        let (_, reader) = try makeReader()
        reader.divide.invoke()
        let panel = try XCTUnwrap(reader.openMenu?.panel)
        XCTAssertTrue(reader.divide.selected)
        XCTAssertTrue(reader.root.bounds.contains(panel.frame))
        let layouts = panel.items.subviews.compactMap { $0 as? MenuTile }
        XCTAssertEqual(layouts.count, SplitPreset.all.count)

        layouts[0].invoke()
        XCTAssertEqual(reader.tab?.views.count, 2)
        XCTAssertNotNil(reader.openMenu, "Choosing a layout keeps the panel open to try another")
        let selected = panel.items.subviews.compactMap { $0 as? MenuTile }.filter(\.selected)
        XCTAssertEqual(selected.count, 1)

        let button = reader.divide.convert(NSPoint(x: 10, y: 10), to: nil)
        XCTAssertTrue(reader.closeMenu(forClickAt: button), "The same click must not open it again")
        XCTAssertNil(reader.openMenu)
        XCTAssertFalse(reader.divide.selected)

        reader.mode.invoke()
        XCTAssertFalse(reader.closeMenu(forClickAt: NSPoint(x: 400, y: 20)), "A click on the page still counts")
        XCTAssertNil(reader.openMenu)
    }
}
