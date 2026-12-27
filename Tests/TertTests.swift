import XCTest
import PDFKit
@testable import Tert

@MainActor
final class TertTests: XCTestCase {
    func sample() throws -> Book {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        return try Importer.load(url)
    }
    // Use the fixture packaged with XCTest so the app never needs access to the source directory.
    private func epubFixture() throws -> URL {
        try XCTUnwrap(Bundle(for: TertTests.self).url(forResource: "Fixture", withExtension: "epub"))
    }

    func testSplitAndRestoration() throws {
        let savedSidebar = Preferences.sidebarOpen
        defer { Preferences.sidebarOpen = savedSidebar }
        let r = Reader()
        r.wantsSidebar = false
        _ = r.view
        let w = NSWindow(contentRect: NSRect(x:0,y:0,width:1060,height:752), styleMask:[.titled,.fullSizeContentView], backing:.buffered,defer:false)
        w.contentViewController = r
        w.setContentSize(NSSize(width:1060,height:752))
        w.contentView?.layoutSubtreeIfNeeded()
        let book = try sample()
        let t = Tab(book)
        r.tabs = [t]
        r.select(t)
        r.toggleSplit()
        XCTAssertTrue(r.panes[0].view.document === r.panes[1].view.document)
        XCTAssertEqual(t.active,1)
        XCTAssertEqual(r.panes[0].pageIndex,0)
        r.pdf.go(to: try XCTUnwrap(book.pdf.page(at: 2)))
        XCTAssertEqual(r.panes[1].pageIndex,2)
        XCTAssertEqual(r.panes[0].pageIndex,0)
        r.zoom(1)
        XCTAssertGreaterThan(r.panes[1].view.scaleFactor,r.panes[0].view.scaleFactor)
        r.zoom(0)
        let second = Tab(book)
        r.tabs.append(second)
        r.select(second)
        XCTAssertNil(r.panes[1].view.document)
        r.select(t)
        XCTAssertEqual(r.panes[1].pageIndex,2)
        XCTAssertEqual(r.panes[0].pageIndex,0)
        XCTAssertTrue(r.tabLine.subviews.compactMap { $0 as? Button }.filter { !$0.title.isEmpty }.count == 3)
        XCTAssertTrue(r.sidebar.isHidden)
        r.toggleSidebar()
        XCTAssertFalse(r.sidebar.isHidden)
        r.full = true
        r.sync()
        XCTAssertTrue(r.hiddenBars)
        r.hover(NSPoint(x:150,y:8))
        XCTAssertFalse(r.hiddenBars)
        r.full = false
        r.toggleFocus()
        XCTAssertFalse(r.isSidebarOpen)
        XCTAssertLessThanOrEqual(r.sidebar.frame.maxX, r.sidebar.frame.width, "It slides out before it is hidden")
        RunLoop.main.run(until: Date().addingTimeInterval(Motion.move + 0.3))
        XCTAssertTrue(r.sidebar.isHidden)
        let closeButton = r.root.window?.standardWindowButton(.closeButton)
        XCTAssertEqual(closeButton?.alphaValue ?? 0, 0)
        r.toggleFocus()
        RunLoop.main.run(until: Date().addingTimeInterval(Motion.move + 0.3))
        XCTAssertEqual(closeButton?.alphaValue ?? 1, 1, "The window's own buttons come back")
        r.arrange(.rows(2))
        XCTAssertEqual(r.split.arrangement, .rows(2))
        r.keepPane(0)
        XCTAssertEqual(t.views.count,1)
        for layout in ReadingLayout.allCases {
            r.layout(layout)
            XCTAssertEqual(r.pdf.displayMode,layout.mode)
            XCTAssertEqual(r.pdf.displayDirection,layout == .horizontal ? .horizontal : .vertical)
        }
        r.close(second)
        r.close(t)
        XCTAssertFalse(r.library.isHidden)
    }

    func testTwoFilesAndLibrary() throws {
        let r = Reader()
        _ = r.view
        r.root.frame = NSRect(x: 0,y: 0,width: 890,height: 600)
        let first = Tab(try sample())
        let epub = try epubFixture()
        let second = try Importer.load(epub)
        r.tabs = [first]
        r.select(first)
        r.addPane(Position(book:second))
        XCTAssertTrue(r.panes[1].view.document === second.pdf)
        XCTAssertFalse(r.panes[0].view.document === second.pdf)
        r.select(nil)
        XCTAssertTrue(r.split.isHidden)
        XCTAssertFalse(r.header.isHidden, "The tabs stay in reach")
        r.leaveLibrary()
        XCTAssertTrue(r.tab === first)
        XCTAssertFalse(r.split.isHidden)
        r.activate(0)
        r.keepPane(0)
        XCTAssertTrue(r.pdf.document === first.views[0].book.pdf)
    }

    func testFloatingControlsAndDashboard() throws {
        let r = Reader()
        _ = r.view
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:900,height:680),styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false)
        w.contentViewController = r
        w.setContentSize(NSSize(width:900,height:680))
        let book = try sample()
        let t = Tab(book)
        r.tabs = [t]
        r.select(t)
        r.root.layoutSubtreeIfNeeded()
        XCTAssertEqual(r.split.frame.maxY,r.root.bounds.maxY,accuracy:0.1)
        XCTAssertLessThan(r.pageControl.shapeFrame.maxY,r.split.frame.maxY)
        XCTAssertTrue(r.pageControl.shapeFrame.intersects(r.split.frame))
        XCTAssertTrue(r.library.cards.isEmpty)
        r.home.invoke()
        XCTAssertFalse(r.library.isHidden)
    }

    func testImports() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:dir) }
        for ext in ["txt","md","rtf","doc","docx","odt"] {
            let url = dir.appendingPathComponent("Example."+ext)
            let source = NSAttributedString(string:"Example text for Tert")
            if let type = Importer.rich[ext] {
                try source.data(from:NSRange(location:0,length:source.length),documentAttributes:[.documentType:type]).write(to:url)
            } else {
                try "# Example text for Tert\n\n**Second** line".write(to:url, atomically:true,encoding:.utf8)
            }
            let book = try Importer.load(url)
            XCTAssertTrue(book.pdf.string?.contains("Example") == true,ext)
        }
        let book = try sample()
        let page = try XCTUnwrap(book.pdf.page(at: 0))
        let image = withExtendedLifetime(book) {
            page.thumbnail(of: CGSize(width: 120, height: 160), for: .mediaBox)
        }
        let bmp = try XCTUnwrap(NSBitmapImageRep(data:try XCTUnwrap(image.tiffRepresentation)))
        for (ext,format) in [("png",NSBitmapImageRep.FileType.png),("jpeg",.jpeg),("tiff",.tiff),("gif",.gif)] {
            let url = dir.appendingPathComponent("Example."+ext)
            try XCTUnwrap(bmp.representation(using:format,properties:[:])).write(to:url)
            XCTAssertEqual(try Importer.load(url).pdf.pageCount,1)
        }
        let bad = dir.appendingPathComponent("bad.epub")
        try Data(repeating:1,count:512).write(to:bad)
        XCTAssertThrowsError(try Importer.load(bad))
    }

    func testEPUBOrder() throws {
        let url = try epubFixture()
        let book = try Importer.load(url)
        let str = try XCTUnwrap(book.pdf.string)
        XCTAssertTrue(str.contains("Chapter One"))
        XCTAssertTrue(str.contains("Chapter Two"))
        XCTAssertLessThan(try XCTUnwrap(str.range(of:"One")?.lowerBound),try XCTUnwrap(str.range(of:"Two")?.lowerBound))
    }
}
