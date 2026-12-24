import XCTest
@testable import Tert

final class DropMapTests: XCTestCase {
    private let area = CGRect(x: 100, y: 52, width: 1000, height: 700)

    private func map(_ panes: [CGRect]? = nil, splits: Bool = true, tabs: Bool = false) -> DropMap {
        DropMap(area: area, panes: panes ?? [area], allowsSplitting: splits, opensTabs: tabs)
    }
    private func placement(_ x: CGFloat, _ y: CGFloat, in map: DropMap? = nil) -> FilePlacement? {
        (map ?? self.map()).target(at: CGPoint(x: x, y: y))?.placement
    }

    func testEdgesSplitAndTheMiddleOpensATab() {
        XCTAssertEqual(placement(110, 400), .split(.left, of: 0))
        XCTAssertEqual(placement(1090, 400), .split(.right, of: 0))
        XCTAssertEqual(placement(600, 60), .split(.top, of: 0))
        XCTAssertEqual(placement(600, 745), .split(.bottom, of: 0))
        XCTAssertEqual(placement(600, 400), .newTab())
        // The left zone is 28% of the width, so it ends at x = 380.
        XCTAssertEqual(placement(379, 400), .split(.left, of: 0))
        XCTAssertEqual(placement(381, 400), .newTab())
        XCTAssertNil(placement(50, 400), "The sidebar is outside the pages")
    }

    func testCornerGoesToTheEdgeThePointIsDeeperInto() {
        XCTAssertEqual(placement(105, 90), .split(.left, of: 0))
        XCTAssertEqual(placement(160, 55), .split(.top, of: 0))
    }

    func testHighlightCoversTheHalfTheDocumentWillTake() {
        XCTAssertEqual(map().target(at: CGPoint(x: 1090, y: 400))?.frame, CGRect(x: 600, y: 52, width: 500, height: 700))
        XCTAssertEqual(map().target(at: CGPoint(x: 600, y: 745))?.frame, CGRect(x: 100, y: 402, width: 1000, height: 350))
        XCTAssertEqual(map().target(at: CGPoint(x: 600, y: 400))?.frame, area)
    }

    func testEachPaneOfASplitHasItsOwnZones() {
        // Panes reach under the header. The highlight stops below it.
        let panes = [CGRect(x: 100, y: 0, width: 400, height: 752), CGRect(x: 501, y: 0, width: 599, height: 752)]
        let split = map(panes)
        XCTAssertEqual(placement(300, 400, in: split), .replace(side: 0))
        XCTAssertEqual(placement(480, 400, in: split), .split(.right, of: 0))
        XCTAssertEqual(placement(520, 400, in: split), .split(.left, of: 1))
        XCTAssertEqual(placement(800, 60, in: split), .split(.top, of: 1))
        let frame = split.target(at: CGPoint(x: 800, y: 400))?.frame
        XCTAssertEqual(frame, CGRect(x: 501, y: 52, width: 599, height: 700))
        // A full tab can still swap a document in, even at an edge.
        XCTAssertEqual(placement(520, 400, in: map(panes, splits: false)), .replace(side: 1))
    }

    func testSeveralFilesAlwaysOpenAsTabs() {
        XCTAssertEqual(placement(110, 400, in: map(tabs: true)), .newTab())
        XCTAssertEqual(placement(110, 400, in: map([area, area], tabs: true)), .newTab())
    }

    func testTabIndexChangesAtEachTabsMiddle() {
        let tabs = [CGRect(x: 0, y: 0, width: 100, height: 28), CGRect(x: 106, y: 0, width: 200, height: 28)]
        XCTAssertEqual([-20, 49, 51, 205, 207, 900].map { DropMap.tabIndex(at: $0, tabs: tabs) }, [0, 0, 1, 1, 2, 2])
        XCTAssertEqual(DropMap.tabIndex(at: 40, tabs: []), 0)
    }
}
