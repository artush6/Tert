import AppKit
import PDFKit
import XCTest
@testable import Tert

final class HeadingFinderTests: XCTestCase {
    /// Notes as a browser or a chat assistant exports them: large headings and no outline.
    static func exportedNotes() throws -> Book {
        let paragraph = String(repeating: "Some ordinary words that make up the body of these notes. ", count: 30)
        let source = "# Lecture notes\n\(paragraph)\n## First chapter\n\(paragraph)\n### A detail\n\(paragraph)\n## Second chapter\n\(paragraph)"
        let pages = try XCTUnwrap(try Importer.paginate(Importer.styled(source, markdown: true)))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
        XCTAssertTrue(pages.write(to: url))
        return try Importer.load(url)
    }

    private func line(_ text: String, _ size: CGFloat, page: Int = 0) -> HeadingFinder.Line {
        .init(text: text, size: size, page: page, top: 700)
    }

    func testFindsHeadingsBySizeWithLevels() throws {
        let book = try Self.exportedNotes()
        let found = HeadingFinder.entries(of: book.pdf)
        XCTAssertEqual(found.map(\.title), ["Lecture notes", "First chapter", "A detail", "Second chapter"])
        XCTAssertEqual(found.map(\.level), [0, 0, 1, 0], "The document's title stands beside its chapters")
        XCTAssertTrue(found.allSatisfy { $0.top != nil })
    }

    func testExercisesCountWithoutLargeType() {
        let lines = [line("Sheet 1", 14), line("Exercice 1 : (Limites). Soit f une fonction", 10),
                     line("Exercice 2", 10), line("Exercise 2 shows that this is a sentence.", 10)]
        let found = HeadingFinder.entries(in: lines, bodySize: 10, pageCount: 1)
        XCTAssertEqual(found.map(\.title), ["Sheet 1", "Exercice 1 (Limites)", "Exercice 2"])
    }

    func testLeavesOutRunningTitlesParagraphsAndFormulas() {
        var lines: [HeadingFinder.Line] = []
        for page in 0..<4 {
            lines.append(line("Analysis page \(page + 1)", 13, page: page))
            lines.append(line("Chapter title \(["One", "Two", "Three", "Four"][page])", 18, page: page))
            lines.append(line("text", 10, page: page))
            lines.append(line("x = 2 + 3 = 5 (7)", 16, page: page))
        }
        // Four lines of one size are an introduction in large type.
        lines += (0..<4).map { line("Words in larger type number \(["a", "b", "c", "d"][$0])", 12, page: 3) }
        let found = HeadingFinder.entries(in: lines, bodySize: 10, pageCount: 4)
        XCTAssertEqual(found.map(\.title), ["One", "Two", "Three", "Four"].map { "Chapter title \($0)" })
    }

    func testAWrappedHeadingIsOneEntry() {
        let lines = [line("A heading that is so long", 16), line("that it needs two lines", 16), line("body", 10), line("Next", 16)]
        XCTAssertEqual(HeadingFinder.entries(in: lines, bodySize: 10, pageCount: 1).map(\.title),
                       ["A heading that is so long that it needs two lines", "Next"])
    }
}
