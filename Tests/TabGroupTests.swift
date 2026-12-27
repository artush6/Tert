import AppKit
import PDFKit
import XCTest
@testable import Tert

@MainActor
final class TabGroupTests: XCTestCase {
    private func reader() -> Reader {
        let reader = Reader()
        reader.view.frame = NSRect(x: 0, y: 0, width: 1100, height: 740)
        return reader
    }

    /// The rows of the group menu, opened the way a click does.
    private func rows(in reader: Reader) -> [MenuRow] {
        reader.closeMenu()
        reader.groupButton.invoke()
        return reader.openMenu?.panel.items.subviews.compactMap { $0 as? MenuRow } ?? []
    }

    private func openSample(_ reader: Reader) throws -> Tab {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let tab = Tab(try Importer.load(url))
        reader.tabs.append(tab)
        reader.select(tab)
        return tab
    }

    private func restore(_ reader: Reader, from defaults: UserDefaults, reopen: Bool = true) {
        let done = expectation(description: "Read saved group")
        guard let session = defaults.dictionary(forKey: "session") else { return XCTFail("No session was saved") }
        reader.restoreSession(session, reopen: reopen) { done.fulfill() }
        wait(for: [done], timeout: 5)
    }

    func testSwitchWithSplitAndEmptyGroup() throws {
        let reader = reader()
        let first = try openSample(reader)
        reader.toggleSplit()
        reader.pdf.go(to: try XCTUnwrap(reader.pdf.document?.page(at: 2)))
        reader.zoom(1)
        let zoom = reader.pdf.scaleFactor
        let second = try openSample(reader)
        reader.select(first)
        XCTAssertTrue(rows(in: reader).contains { $0.accessibilityLabel() == "Group These Tabs" })

        reader.createGroup(named: "Study", withCurrentTabs: true)
        let study = reader.currentGroup
        XCTAssertTrue(reader.ordinaryTabs.tabs.isEmpty)
        XCTAssertEqual(study.tabs.count, 2)
        reader.createGroup(named: "Empty", withCurrentTabs: false)
        XCTAssertNil(reader.tab)
        XCTAssertFalse(reader.library.isHidden)
        XCTAssertEqual(reader.groupButton.title, "Empty")

        let row = try XCTUnwrap(rows(in: reader).first { $0.accessibilityLabel() == "Study" })
        row.invoke()
        XCTAssertNil(reader.openMenu, "A choice closes the menu")
        XCTAssertTrue(reader.tab === first)
        XCTAssertEqual(reader.tab?.active, 1)
        XCTAssertEqual(reader.panes[1].pageIndex, 2)
        XCTAssertEqual(reader.pdf.scaleFactor, zoom, accuracy: 0.001)
        XCTAssertTrue(reader.tabs.last === second)
        XCTAssertEqual(reader.panes.count, 2)
    }

    func testNamingAGroupInTheMenuRefusesATakenName() throws {
        let reader = reader()
        _ = try openSample(reader)
        reader.createGroup(named: "Study", withCurrentTabs: false)
        try XCTUnwrap(rows(in: reader).first { $0.accessibilityLabel() == "New Group" }).invoke()
        let field = try XCTUnwrap(reader.openMenu?.panel.field)
        field.input.stringValue = "  study "
        field.submit()
        XCTAssertEqual(reader.namedGroups.count, 1)
        let again = try XCTUnwrap(reader.openMenu?.panel.field, "The menu stays open to change the name")
        XCTAssertEqual(again.input.stringValue, "study")
        again.input.stringValue = "Work"
        again.submit()
        XCTAssertNil(reader.openMenu)
        XCTAssertEqual(reader.namedGroups.map(\.name), ["Study", "Work"])
        XCTAssertEqual(reader.currentGroup.name, "Work")
    }

    func testMoveAndUngroupKeepTheSameTabs() throws {
        let reader = reader()
        let first = try openSample(reader)
        reader.createGroup(named: "Work", withCurrentTabs: false)
        let work = reader.currentGroup
        let second = try openSample(reader)
        reader.switchGroup(to: reader.ordinaryTabs)
        reader.moveTab(first, to: work)
        XCTAssertNil(reader.tab)
        XCTAssertTrue(reader.tabs.isEmpty)
        reader.leaveLibrary()
        XCTAssertNil(reader.tab)
        reader.switchGroup(to: work)
        XCTAssertTrue(reader.tab === first)
        reader.removeCurrentGroup()
        XCTAssertTrue(reader.namedGroups.isEmpty)
        XCTAssertTrue(reader.tab === first)
        XCTAssertTrue(reader.tabs.first === second)
        XCTAssertEqual(reader.tabs.count, 2)
    }

    func testQuitRestoreAndSaveBeforeVisitingInactiveGroups() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let original = reader()
        _ = try openSample(original)
        original.createGroup(named: "Work", withCurrentTabs: false)
        _ = try openSample(original)
        original.addPane(at: .bottom)
        original.zoom(1)
        let scale = original.pdf.scaleFactor
        defaults.set(original.sessionRecord(), forKey: "session")

        let restored = reader()
        restore(restored, from: defaults)
        XCTAssertEqual(restored.currentGroup.name, "Work")
        XCTAssertEqual(restored.tab?.views.count, 2)
        XCTAssertEqual(restored.tab?.active, 1)
        XCTAssertEqual(restored.split.arrangement, .rows(2))
        XCTAssertEqual(restored.pdf.scaleFactor, scale, accuracy: 0.001)
        XCTAssertTrue(restored.ordinaryTabs.tabs.isEmpty)
        XCTAssertEqual(restored.ordinaryTabs.count, 1)
        defaults.set(restored.sessionRecord(), forKey: "session")

        let next = reader()
        restore(next, from: defaults)
        let shared = next.pdf.document
        next.switchGroup(to: next.ordinaryTabs)
        let loaded = expectation(description: "Load ordinary tabs on demand")
        Importer.queue.async { DispatchQueue.main.async { loaded.fulfill() } }
        wait(for: [loaded], timeout: 5)
        XCTAssertEqual(next.tabs.count, 1)
        XCTAssertTrue(next.pdf.document === shared)
        let disabled = reader()
        restore(disabled, from: defaults, reopen: false)
        XCTAssertNil(disabled.tab)
        XCTAssertEqual(disabled.namedGroups.first?.name, "Work")
        XCTAssertTrue(disabled.namedGroups.first?.tabs.isEmpty == true)
    }

    func testLegacySessionKeepsRemainingSideWhenFileIsMissing() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let url = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let entry: [String: Any] = [
            "paths": ["/missing-\(UUID().uuidString).pdf", url.path],
            "pages": [0, 2], "styles": ["Book with Cover", "Single Page"], "active": 1
        ]
        defaults.set(["tabs": [entry], "selected": 0], forKey: "session")
        let restored = reader()
        restore(restored, from: defaults)
        XCTAssertEqual(restored.tab?.views.count, 1)
        XCTAssertEqual(restored.tab?.active, 0)
        XCTAssertEqual(restored.pane.style, .page)
        XCTAssertEqual(restored.pane.pageIndex, 2)
        XCTAssertTrue(restored.pane.bestFit)
    }

    func testFourPanesSurviveASessionWithAMissingFile() throws {
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = try ["a", "b", "c", "d"].map { name in
            let url = folder.appendingPathComponent(name + ".pdf")
            try FileManager.default.copyItem(at: sample, to: url)
            return url
        }
        let tab = Tab(try Importer.load(files[0]))
        tab.insert(Position(book: try Importer.load(files[1]), index: 1), at: .right, of: 0)
        tab.insert(Position(book: try Importer.load(files[2]), index: 2), at: .bottom, of: 1)
        tab.insert(Position(book: try Importer.load(files[3]), index: 3), at: .right, of: 2)
        tab.arrangement = tab.arrangement.settingFraction(0.3, at: [])
        let record: [String: Any] = ["tabs": [GroupSession.entry(tab)], "selected": 0]

        let whole = try XCTUnwrap(GroupSession.restore(record, reusing: []).tabs.first)
        XCTAssertEqual(whole.views.map(\.index), [0, 1, 2, 3])
        XCTAssertEqual(whole.arrangement, tab.arrangement)
        XCTAssertEqual(whole.active, 3)

        try FileManager.default.removeItem(at: files[1])
        let partial = try XCTUnwrap(GroupSession.restore(record, reusing: []).tabs.first)
        XCTAssertEqual(partial.views.map(\.index), [0, 2, 3])
        XCTAssertEqual(partial.arrangement, tab.arrangement.removing(1))
        XCTAssertEqual(partial.active, 2)
    }
}
