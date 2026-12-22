import XCTest
import PDFKit
@testable import Tert

final class LaTeXTests: XCTestCase {
    private func makeProject() throws -> URL {
        let project = FileManager.default.temporaryDirectory.appendingPathComponent("Tert's project \(UUID())")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: false)
        addTeardownBlock { try FileManager.default.removeItem(at: project) }
        return project
    }

    func testSourceFallbackPreservesCommandsAndMarkup() throws {
        let project = try makeProject()
        let url = project.appendingPathComponent("Notes.TEX")
        let source = #"""
        \documentclass{article}
        \begin{document}
        \UnknownTertCommand{**bold**}
        # heading
        \end{document}
        """#
        try source.write(to: url, atomically: true, encoding: .utf8)
        let book = try Importer.load(url)
        XCTAssertEqual(book.url, url)
        let text = try XCTUnwrap(book.pdf.string)
        XCTAssertTrue(text.contains("LaTeX source"))
        XCTAssertTrue(text.contains(#"\UnknownTertCommand{**bold**}"#))
        XCTAssertTrue(text.contains("# heading"))
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), source)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: project.path), ["Notes.TEX"])
    }

    func testEmptyAndOversizedSourcesFail() throws {
        let url = try makeProject().appendingPathComponent("Empty.tex")
        try Data().write(to: url)
        XCTAssertThrowsError(try Importer.load(url))
        let file = try FileHandle(forWritingTo: url)
        try file.truncate(atOffset: 24 * 1024 * 1024 + 1)
        try file.close()
        XCTAssertThrowsError(try Importer.load(url))
    }

    func testProjectCannotIncludeSourceThroughAnOutsideLink() throws {
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: "/Library/TeX/texbin/pdflatex"))
        let project = try makeProject()
        let outside = try makeProject().appendingPathComponent("outside.tex")
        try "Outside chapter".write(to: outside, atomically: true, encoding: .utf8)
        try FileManager.default.createSymbolicLink(at: project.appendingPathComponent("chapter.tex"),
                                                  withDestinationURL: outside)
        let url = project.appendingPathComponent("main.tex")
        let source = #"\documentclass{article}\begin{document}\input{chapter}\end{document}"#
        try source.write(to: url, atomically: true, encoding: .utf8)
        let text = try XCTUnwrap(Importer.load(url).pdf.string)
        XCTAssertTrue(text.contains("LaTeX source"))
        XCTAssertFalse(text.contains("Outside chapter"))
    }

    func testTypesetProjectResolvesReferencesWithoutChangingFiles() throws {
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: "/Library/TeX/texbin/pdflatex"))
        let project = try makeProject()
        let url = project.appendingPathComponent("-My notes.tex")
        let chapter = project.appendingPathComponent("chapter.tex")
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        try FileManager.default.copyItem(at: sample, to: project.appendingPathComponent("figure.pdf"))
        let source = #"""
        \documentclass{article}
        \usepackage{graphicx}
        \begin{document}
        \section{Sums}\label{sum}
        \[\sum_{k=1}^n k = \frac{n(n+1)}2\]
        \includegraphics[width=2cm]{figure.pdf}
        \newpage
        \input{chapter}
        \end{document}
        """#
        try source.write(to: url, atomically: true, encoding: .utf8)
        try #"See Section~\ref{sum}."#.write(to: chapter, atomically: true, encoding: .utf8)
        let book = try Importer.load(url)
        XCTAssertEqual(book.url, url)
        XCTAssertEqual(book.pdf.pageCount, 2)
        XCTAssertTrue(book.pdf.page(at: 1)?.string?.contains("See Section 1.") == true)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), source)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: project.path).sorted(),
                       ["-My notes.tex", "chapter.tex", "figure.pdf"])
    }
}
