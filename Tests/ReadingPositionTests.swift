import AppKit
import PDFKit
import XCTest
@testable import Tert

/// Reloading a pane happens on every tab switch, split and drop, so it must not move the page.
@MainActor
final class ReadingPositionTests: XCTestCase {
    private var window: NSWindow?

    func testReloadingKeepsAFittedPageStill() throws {
        let reader = try makeReader()
        assertReloadingKeepsPageStill(in: reader)
    }

    func testReloadingKeepsAZoomedAndScrolledPageStill() throws {
        let reader = try makeReader()
        reader.zoom(1)
        reader.zoom(1)
        reader.pdf.go(to: try XCTUnwrap(reader.pdf.document?.page(at: 1)))
        let clip = try XCTUnwrap(reader.pdf.documentView?.enclosingScrollView?.contentView)
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: clip.bounds.minY + 130))
        assertReloadingKeepsPageStill(in: reader)
    }

    func testSplittingAndClosingKeepsThePageBelowTheHeader() throws {
        let reader = try makeReader()
        let before = try pageTop(0, in: reader.panes[0])
        for _ in 1...3 {
            reader.addPane(at: .right)
            reader.keepPane(0)
        }
        XCTAssertEqual(try pageTop(0, in: reader.panes[0]), before, accuracy: 1)
    }

    func testAPageStaysBelowTheHeaderWhenItsPaneLosesThePageControls() throws {
        let reader = try makeReader()
        // The page controls now cover only the lower pane, so the upper one's bottom inset is gone.
        reader.addPane(at: .bottom)
        let upper = reader.panes[0]
        XCTAssertGreaterThanOrEqual(try pageTop(0, in: upper), upper.insets.top)
        XCTAssertLessThan(try pageTop(0, in: upper), upper.insets.top + 24)
        XCTAssertGreaterThanOrEqual(try pageTop(0, in: reader.panes[1]), 0)
    }

    func testResizingTheWindowKeepsThePage() throws {
        let reader = try makeReader()
        let pane = reader.panes[0]
        pane.view.go(to: try XCTUnwrap(pane.view.document?.page(at: 2)))
        for size in [NSSize(width: 700, height: 480), NSSize(width: 1400, height: 900), NSSize(width: 1080, height: 760)] {
            window?.setContentSize(size)
            window?.contentView?.layoutSubtreeIfNeeded()
            XCTAssertEqual(try pageTop(2, in: pane), pane.insets.top + 12, accuracy: 12, "\(size)")
        }
    }

    func testMovingTheDividerKeepsThePage() throws {
        // Next to the side bar the panes get so narrow that the zoom changes a lot.
        for sidebar in [false, true] { try checkDivider(sidebar: sidebar) }
    }

    private func checkDivider(sidebar: Bool) throws {
        let reader = try makeReader(sidebar: sidebar)
        // The last two pages fit together in the narrowest pane, so page 3 couldn't reach the top there.
        let page = sidebar ? 1 : 2
        reader.pdf.go(to: try XCTUnwrap(reader.pdf.document?.page(at: page)))
        reader.addPane(at: .right)
        for fraction in [0.3, 0.7, 0.5] {
            reader.arrange(.split(sideBySide: true, fraction: fraction, first: .pane, second: .pane))
            for pane in reader.visiblePanes {
                XCTAssertEqual(try pageTop(page, in: pane), pane.insets.top + 12, accuracy: 12, "\(fraction)")
            }
        }
    }

    func testEveryLayoutReopensOnThePageItWasLeftOn() throws {
        let reader = try makeReader()
        for layout in ReadingLayout.allCases {
            reader.tab?.views[0].style = layout
            reader.tab?.views[0].index = 2
            reader.tab?.views[0].point = nil
            reader.render()
            reader.save()
            let index = try XCTUnwrap(reader.tab?.views[0].index)
            for _ in 1...3 { reader.render(); reader.save() }
            XCTAssertEqual(reader.tab?.views[0].index, index, layout.rawValue)
            if layout.columns == 1 { XCTAssertEqual(index, 2, layout.rawValue) }
        }
    }

    private func makeReader(sidebar: Bool = false) throws -> Reader {
        let reader = Reader()
        reader.wantsSidebar = sidebar
        // The title bar overlaps the pages here, as in the app: PDFKit's error depends on it.
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 760),
                              styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.contentViewController = reader
        window.setContentSize(NSSize(width: 1080, height: 760))
        self.window = window
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let tab = Tab(try Importer.load(sample))
        reader.tabs = [tab]
        reader.select(tab)
        return reader
    }

    private func assertReloadingKeepsPageStill(in reader: Reader, line: UInt = #line) {
        do {
            let before = try pageTop(1, in: reader.panes[0])
            for _ in 1...3 {
                reader.save()
                reader.render()
            }
            XCTAssertEqual(try pageTop(1, in: reader.panes[0]), before, accuracy: 1, line: line)
        } catch {
            XCTFail("\(error)", line: line)
        }
    }

    /// The distance from the top of the pane down to the top of a page.
    private func pageTop(_ index: Int, in pane: Pane) throws -> CGFloat {
        let page = try XCTUnwrap(pane.view.document?.page(at: index))
        let frame = pane.view.convert(page.bounds(for: pane.view.displayBox), from: page)
        return pane.view.bounds.height - frame.maxY
    }
}
