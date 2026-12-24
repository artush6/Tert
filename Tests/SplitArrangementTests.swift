import XCTest
@testable import Tert

final class SplitArrangementTests: XCTestCase {
    private let area = CGRect(x: 0, y: 0, width: 1201, height: 801)
    private func frames(_ arrangement: SplitArrangement) -> [CGRect] { arrangement.measure(in: area).panes }

    func testAddingToEvenColumnsGivesThirds() {
        let three = SplitArrangement.columns(2).splitting(1, at: .right)
        XCTAssertEqual(three, .columns(3))
        let widths = frames(three).map(\.width)
        XCTAssertEqual(widths.reduce(0, +) + 2, 1201)
        XCTAssertLessThanOrEqual(widths.max()! - widths.min()!, 1)
    }

    func testSplitOnlyTheChosenPane() {
        let result = SplitArrangement.columns(2).splitting(0, at: .bottom)
        XCTAssertEqual(frames(result), [CGRect(x: 0, y: 0, width: 600, height: 400),
                                        CGRect(x: 0, y: 401, width: 600, height: 400),
                                        CGRect(x: 601, y: 0, width: 600, height: 801)])
    }

    func testDraggedSizesSurviveAddingAndRemovingElsewhere() {
        let uneven = SplitArrangement.columns(2).settingFraction(0.7, at: [])
        let added = uneven.splitting(1, at: .bottom)
        XCTAssertEqual(frames(added)[0].width, 840)
        XCTAssertEqual(added.removing(2), uneven)
    }

    func testRemovingGivesRoomToTheNeighbor() {
        let result = SplitArrangement.columns(2).splitting(1, at: .bottom)
        XCTAssertEqual(result.removing(0), .rows(2))
        XCTAssertEqual(result.removing(2), .columns(2))
        XCTAssertEqual(SplitArrangement.pane.removing(0), .pane)
    }

    func testDividerKeepsPanesUsable() {
        let narrow = SplitArrangement.columns(2).settingFraction(0.01, at: [])
        XCTAssertEqual(frames(narrow)[0].width, 185)
        // Three panes to the right of the outer divider need room for each minimum.
        let nested = SplitArrangement.split(sideBySide: true, fraction: 0.99, first: .pane, second: .columns(3))
        XCTAssertEqual(frames(nested).map(\.width).min(), 185)
        // Six columns cannot all reach the minimum here. They must still have positive sizes.
        let crowded = SplitArrangement.columns(6).measure(in: CGRect(x: 0, y: 0, width: 660, height: 460)).panes
        XCTAssertGreaterThan(crowded.map(\.width).min()!, 100)
    }

    func testPresetsAreEvenAndWithinTheLimit() {
        for preset in SplitPreset.all {
            XCTAssertEqual(preset.arrangement, preset.arrangement.evened(), preset.title)
            XCTAssertLessThanOrEqual(preset.arrangement.count, SplitArrangement.maximumPanes)
        }
    }

    func testRecordRoundTripAndDamage() throws {
        for preset in SplitPreset.all {
            let data = try PropertyListSerialization.data(fromPropertyList: preset.arrangement.record, format: .binary, options: 0)
            let read = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            XCTAssertEqual(SplitArrangement(record: try XCTUnwrap(read)), preset.arrangement)
        }
        XCTAssertNil(SplitArrangement(record: ["sideBySide": true, "first": [String: Any]()]))
        XCTAssertNil(SplitArrangement(record: SplitArrangement.columns(7).record))
    }

    private func names(_ tab: Tab) -> [String] { tab.views.map(\.book.name) }
    private func position(_ name: String) -> Position {
        Position(book: Book(url: URL(fileURLWithPath: "/\(name)"), pdf: .init()))
    }

    func testTabKeepsDocumentsWithTheirPanes() {
        let tab = Tab(position("a").book)
        tab.insert(position("b"), at: .right, of: 0)
        tab.insert(position("c"), at: .bottom, of: 1)
        tab.insert(position("d"), at: .left, of: 0)
        XCTAssertEqual(names(tab), ["d", "a", "b", "c"])
        XCTAssertEqual(tab.active, 0)

        tab.move(0, to: .right, of: 3)
        XCTAssertEqual(names(tab), ["a", "b", "c", "d"])
        XCTAssertEqual(tab.active, 3)
        tab.swap(3, with: 0)
        XCTAssertEqual(names(tab), ["d", "b", "c", "a"])
        XCTAssertEqual(tab.active, 0)
        tab.remove(1)
        XCTAssertEqual(names(tab), ["d", "c", "a"])
        XCTAssertEqual(tab.arrangement.count, 3)

        tab.arrange(SplitPreset.all.last!.arrangement)
        XCTAssertEqual(names(tab), ["d", "c", "a", "d", "d", "d"])
        tab.insert(position("e"), at: .right, of: 0)
        XCTAssertEqual(tab.views.count, 6, "A full tab stays as it is")
    }
}
