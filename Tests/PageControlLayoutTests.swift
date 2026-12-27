import XCTest
@testable import Tert

final class PageControlLayoutTests: XCTestCase {
    func testOpensToTheLeftFromAFixedCorner() {
        for digits in 1...5 {
            let small = PageControlLayout(digits: digits, isOpen: false).frames.shape
            let open = PageControlLayout(digits: digits, isOpen: true).frames.shape
            XCTAssertEqual(small.maxX, open.maxX)
            XCTAssertEqual(small.minY, open.minY)
            XCTAssertLessThan(small.width, open.width - 100)
            let size = PageControlLayout.size(digits: digits)
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(open))
        }
    }

    func testOpenPartsStayInsideInReadingOrder() {
        for digits in 1...5 {
            let frames = PageControlLayout(digits: digits, isOpen: true).frames
            let parts = [frames.previous, frames.number, frames.total, frames.next, frames.rule,
                         frames.minus, frames.scale, frames.plus]
            for (left, right) in zip(parts, parts.dropFirst()) { XCTAssertLessThanOrEqual(left.maxX, right.minX) }
            for part in parts { XCTAssertTrue(frames.shape.contains(part)) }
        }
    }
}
