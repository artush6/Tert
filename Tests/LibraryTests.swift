import AppKit
import XCTest
@testable import Tert

/// The reading history, where covers go, and the library that shows them.
@MainActor
final class LibraryTests: XCTestCase {
    private var store: UserDefaults!
    private var suite = ""
    private var folder: URL!

    override func setUp() async throws {
        suite = "Tert.LibraryTests." + UUID().uuidString
        store = UserDefaults(suiteName: suite)
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).standardizedFileURL
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    override func tearDown() async throws {
        store.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private func file(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("text".utf8).write(to: url)
        return url
    }

    func testHistoryKeepsTheNewestFirstWithoutRepeats() {
        let history = ReadingHistory(store: store)
        for name in ["a", "b", "a"] { history.note(URL(fileURLWithPath: "/\(name).pdf"), aspect: name == "b" ? 1.4 : nil) }
        XCTAssertEqual(history.entries.map(\.path), ["/a.pdf", "/b.pdf"])
        history.note(URL(fileURLWithPath: "/b.pdf"), aspect: nil)
        XCTAssertEqual(history.entries.first, .init(path: "/b.pdf", aspect: 1.4), "Opening again keeps the page's shape")
        for index in 0..<400 { history.note(URL(fileURLWithPath: "/\(index).pdf"), aspect: nil) }
        XCTAssertEqual(history.entries.count, 300)
        XCTAssertEqual(ReadingHistory(store: store).entries.first?.path, "/399.pdf", "It is stored")
    }

    func testHistoryStartsFromEarlierFilesOnlyOnce() {
        store.set(["/pinned.pdf"], forKey: "pinnedFiles")
        let session: [String: Any] = [
            "tabs": [["paths": ["/tab.pdf", "/recent.pdf"]]],
            "groups": [["name": "Study", "tabs": [["paths": ["/group.pdf"]]]]],
            "windows": [["tabs": [["paths": ["/window.pdf"]]]]]
        ]
        let history = ReadingHistory(store: store)
        history.adoptEarlierFiles(recent: [URL(fileURLWithPath: "/recent.pdf")], session: session)
        XCTAssertEqual(history.entries.map(\.path), ["/recent.pdf", "/pinned.pdf", "/tab.pdf", "/group.pdf", "/window.pdf"])
        history.clear()
        XCTAssertEqual(history.entries.map(\.path), ["/pinned.pdf"], "Pinned documents stay")
        history.adoptEarlierFiles(recent: [URL(fileURLWithPath: "/recent.pdf")], session: session)
        XCTAssertEqual(history.entries.count, 1, "A cleared list stays cleared")
    }

    func testCoversStandOnOneLineAndStayInsideTheWidth() {
        let layout = CoverLayout(width: 700, coverHeight: 200)
        let result = layout.place([.init(aspects: [0.707, 1.6, 0.707, 0.707, 0.3])])
        XCTAssertEqual(result.covers.count, 5)
        XCTAssertTrue(result.covers.allSatisfy { $0.maxX <= 700 && $0.maxY > 0 })
        let firstRow = result.covers.filter { $0.maxY == 200 }
        XCTAssertGreaterThan(firstRow.count, 2)
        for (left, right) in zip(firstRow, firstRow.dropFirst()) { XCTAssertGreaterThan(right.minX, left.maxX) }
        XCTAssertEqual(result.covers[1].width / result.covers[1].height, 1.6, accuracy: 0.02)
        XCTAssertLessThan(result.covers[1].height, 200, "A slide is not as tall as a page")
        XCTAssertGreaterThan(try XCTUnwrap(result.covers.last).minY, 200)
    }

    func testLibraryShowsPinsFoldersAndSearchResults() throws {
        let history = ReadingHistory(store: store)
        for name in ["One/Algebra.txt", "Two/Analysis.txt", "One/Notes.txt"] { history.note(try file(name), aspect: 0.7) }
        history.note(folder.appendingPathComponent("Gone.pdf"), aspect: nil)
        let library = Library(history: history)
        library.frame = NSRect(x: 0, y: 0, width: 900, height: 700)
        library.reload()
        library.layoutSubtreeIfNeeded()
        func names() -> [String] { library.cards.map { $0.entry.url.deletingPathExtension().lastPathComponent } }
        XCTAssertEqual(names(), ["Notes", "Analysis", "Algebra"], "Files that are gone don't show")

        library.cards[2].pin.invoke()
        library.show(.pinned)
        XCTAssertEqual(names(), ["Algebra"])
        library.show(.folders)
        XCTAssertEqual(names(), ["Notes", "Algebra", "Analysis"])
        library.show(.recent)
        library.search.setOpen(true)
        library.search.input.stringValue = "ana"
        library.search.changed("ana")
        XCTAssertEqual(names(), ["Analysis"])
        library.search.setOpen(false)
        XCTAssertEqual(names().count, 3)
    }
}
