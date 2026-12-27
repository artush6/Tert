import AppKit
import XCTest
@testable import Tert

@MainActor
final class ReaderLayoutTests: XCTestCase {
    private func makeWindow() throws -> (NSWindow, Reader) {
        let reader = Reader()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 760),
            styleMask: [.titled, .resizable, .fullSizeContentView, .closable, .miniaturizable],
            backing: .buffered, defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbar = NSToolbar(identifier: "Tert.LayoutTests")
        window.toolbarStyle = .unified
        window.contentViewController = reader
        window.setContentSize(NSSize(width: 1080, height: 760))
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let tab = Tab(try Importer.load(sample))
        reader.tabs = [tab]
        reader.select(tab)
        return (window, reader)
    }

    private func resize(_ window: NSWindow, width: CGFloat, height: CGFloat = 700) {
        window.setContentSize(NSSize(width: width, height: height))
        window.contentView?.layoutSubtreeIfNeeded()
    }

    // Use a temporary override so tests leave the user's saved tab style alone.
    private func withStyle(_ style: TabBarStyle, run: () throws -> Void) rethrows {
        let defaults = UserDefaults.standard
        let saved = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        var temporary = saved
        temporary["tabBarStyle"] = style.rawValue
        defaults.setVolatileDomain(temporary, forName: UserDefaults.argumentDomain)
        defer { defaults.setVolatileDomain(saved, forName: UserDefaults.argumentDomain) }
        try run()
    }

    func testWideTabFitsInSameLayoutPassAndKeepsItsButtons() throws {
        try withStyle(.wide) {
            let (window, reader) = try makeWindow()
            XCTAssertEqual(Preferences.tabBarStyle, .wide)
            let originalButtons = reader.tabLine.subviews.compactMap { $0 as? Button }
            for width in [660, 981, 1278, 661, 1080] {
                resize(window, width: CGFloat(width))
                XCTAssertEqual(reader.tabLine.frame.width, reader.tabsView.bounds.width, accuracy: 1)
                XCTAssertTrue(reader.allTabs.isHidden, "One short title fits even at the minimum window width")
                XCTAssertEqual(reader.tabLine.subviews.compactMap { $0 as? Button }, originalButtons)
            }
        }
    }

    func testTrailingControlsKeepTheirPlacesAndShowOnlyIcons() throws {
        let (window, reader) = try makeWindow()
        let buttons = [reader.mode, reader.divide, reader.findButton, reader.focus]
        reader.toggleSplit()
        let splitImage = try XCTUnwrap(reader.divide.image)
        for width in [900, 660, 1081, 1420, 773] {
            reader.sync()
            resize(window, width: CGFloat(width))
            let group = reader.viewGroup
            XCTAssertEqual(reader.header.bounds.width - group.frame.maxX, 16, accuracy: 0.01)
            XCTAssertTrue(reader.divide.image === splitImage, "Unchanged split state should keep the same symbol")
            XCTAssertTrue(buttons.allSatisfy(\.title.isEmpty))
            var end: CGFloat = 0
            for button in buttons {
                let frame = button.convert(button.bounds, to: group)
                XCTAssertGreaterThanOrEqual(frame.minX, end, "Buttons must not overlap")
                XCTAssertEqual(frame.midY, group.bounds.midY, accuracy: 0.01)
                XCTAssertTrue(group.bounds.contains(frame))
                XCTAssertNotNil(button.image)
                end = frame.maxX
            }
        }
    }

    func testCompactSplitRefitsAfterGrowingWindow() throws {
        try withStyle(.compact) {
            let (window, reader) = try makeWindow()
            resize(window, width: 660)
            let book = try XCTUnwrap(reader.tab?.views.first?.book)
            let longName = URL(fileURLWithPath: "/Example document with a long title for a resize test.pdf")
            let tab = Tab(Book(url: longName, pdf: book.pdf))
            reader.tabs = [tab]
            reader.select(tab)
            reader.toggleSplit()
            XCTAssertTrue(reader.allTabs.isHidden)
            XCTAssertTrue(reader.tabsView.bounds.contains(reader.tabLine.frame))
            let narrowWidth = reader.tabLine.frame.width
            resize(window, width: 1280)
            XCTAssertGreaterThan(reader.tabLine.frame.width, narrowWidth)
            XCTAssertTrue(reader.allTabs.isHidden)
            XCTAssertLessThan(reader.tabGroup.frame.maxX, reader.viewGroup.frame.minX)
        }
    }

    func testFloatingControlsKeepTheChosenSideInBothSplitDirections() throws {
        let (window, reader) = try makeWindow()
        func click(_ view: NSView) {
            let center = NSPoint(x: view.bounds.midX, y: view.bounds.midY)
            reader.activatePane(at: view.convert(center, to: nil))
        }
        let controls = [reader.pageControl.previous, reader.pageControl.number, reader.pageControl.next, reader.pageControl.minus, reader.pageControl.scale, reader.pageControl.plus,
                        reader.groupButton, reader.divide, reader.mode, reader.focus]
        for sideBySide in [true, false] {
            reader.arrange(sideBySide ? .columns(2) : .rows(2))
            resize(window, width: sideBySide ? 1000 : 850)
            for index in [0, 1] {
                click(reader.panes[index])
                // The control sits in the active pane and opens under the pointer.
                reader.root.layoutSubtreeIfNeeded()
                reader.pageControl.setOpen(true, animated: false)
                XCTAssertEqual(reader.tab?.active, index)
                for control in controls {
                    click(control)
                    XCTAssertEqual(reader.tab?.active, index, "Control: \(control.toolTip ?? "page")")
                }
                let other = reader.panes[1 - index].view
                let otherScale = other.scaleFactor
                let original = reader.pdf.scaleFactor
                let center = NSPoint(x: reader.pageControl.plus.bounds.midX, y: reader.pageControl.plus.bounds.midY)
                let parent = try XCTUnwrap(reader.root.superview)
                let target = reader.root.hitTest(reader.pageControl.plus.convert(center, to: parent))
                XCTAssertTrue(target === reader.pageControl.plus)
                reader.pageControl.plus.performClick(nil)
                XCTAssertGreaterThan(reader.pdf.scaleFactor, original)
                XCTAssertEqual(other.scaleFactor, otherScale, accuracy: 0.001)
            }
        }
    }

    func testPageFieldAndPreviousButtonOnlyNavigateTheActiveSide() throws {
        let (window, reader) = try makeWindow()
        reader.toggleSplit()
        resize(window, width: 900)
        let field = reader.pageControl.number
        let middle = NSPoint(x: field.bounds.midX, y: field.bounds.midY)
        reader.activatePane(at: field.convert(middle, to: nil))
        field.stringValue = "3"
        reader.jump()
        XCTAssertEqual(reader.panes[0].pageIndex, 0)
        XCTAssertEqual(reader.panes[1].pageIndex, 2)

        let previous = reader.pageControl.previous
        let center = NSPoint(x: previous.bounds.midX, y: previous.bounds.midY)
        reader.activatePane(at: previous.convert(center, to: nil))
        previous.performClick(nil)
        XCTAssertEqual(reader.panes[0].pageIndex, 0)
        XCTAssertEqual(reader.panes[1].pageIndex, 1)
        XCTAssertEqual(reader.tab?.active, 1)
    }

    func testHeaderUsesWholePixelsAtBothBackingScales() {
        for scale: CGFloat in [1, 2] {
            for width: CGFloat in [660.25, 880.5, 1200.75] {
                let header = HeaderLayout(width: width, leadingInset: 87.3, backingScale: scale)
                for group in [header.navigation, header.actions, header.tabs] {
                    let x = group.minX * scale
                    XCTAssertEqual(x, x.rounded())
                }
                XCTAssertFalse(header.navigation.intersects(header.tabs))
                XCTAssertFalse(header.actions.intersects(header.tabs))
            }
        }
    }
}
