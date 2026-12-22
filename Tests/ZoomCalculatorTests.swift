import XCTest
@testable import Tert

final class ZoomCalculatorTests: XCTestCase {
    func testTallPageFitsUnderHeader() {
        let calculator = ZoomCalculator(viewport: CGSize(width: 1002, height: 866),
                                        page: CGSize(width: 600, height: 1000), columns: 1)
        XCTAssertEqual(calculator.fitPage(header: 52, gap: 12), 0.8, accuracy: 0.0001)
    }

    func testSpreadReservesTwoGapsAndFitsAcross() {
        let calculator = ZoomCalculator(viewport: CGSize(width: 926, height: 1000),
                                        page: CGSize(width: 600, height: 800), columns: 2)
        XCTAssertEqual(calculator.fitPage(header: 52, gap: 12), 0.75, accuracy: 0.0001)
    }

    func testWidthKeepsSideMarginsAndBookSpine() {
        let calculator = ZoomCalculator(viewport: CGSize(width: 1248, height: 600),
                                        page: CGSize(width: 600, height: 800), columns: 2)
        XCTAssertEqual(calculator.fitWidth(), 1)
    }

    func testTemporaryEmptySizesStayWithinViewLimits() {
        let small = ZoomCalculator(viewport: .zero, page: .zero, columns: 1)
        XCTAssertEqual(small.fitPage(header: 52, gap: 0), 0.01)
        XCTAssertEqual(small.fitWidth(), 0.01)
        let large = ZoomCalculator(viewport: CGSize(width: 800, height: 600), page: .zero, columns: 1)
        XCTAssertEqual(large.fitPage(header: 52, gap: 0), 12)
        XCTAssertEqual(large.fitWidth(), 12)
    }
}
