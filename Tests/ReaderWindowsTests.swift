import AppKit
import XCTest
@testable import Tert

/// Closing, saving and restoring more than one window.
@MainActor
final class ReaderWindowsTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() async throws {
        suite = "Tert.WindowTests." + UUID().uuidString
        defaults = UserDefaults(suiteName: suite)
    }
    override func tearDown() async throws { defaults.removePersistentDomain(forName: suite) }

    private func addTab(to item: ReaderWindow) throws {
        let sample = try XCTUnwrap(Bundle.main.url(forResource: "First Pages", withExtension: "pdf"))
        item.reader.insert(Tab(try Importer.load(sample)))
    }

    private func restored(reopen: Bool = true) -> ReaderWindows {
        let windows = ReaderWindows()
        windows.add()
        let done = expectation(description: "Restore every window")
        windows.restoreSession(from: defaults, reopen: reopen) { done.fulfill() }
        wait(for: [done], timeout: 5)
        return windows
    }

    func testEveryWindowComesBackWithItsTabsAndFrame() throws {
        let windows = ReaderWindows()
        let first = windows.add()
        try addTab(to: first)
        let second = windows.add(frame: NSRect(x: 60, y: 60, width: 800, height: 600))
        try addTab(to: second)
        try addTab(to: second)
        second.reader.createGroup(named: "Study", withCurrentTabs: false)
        windows.add()
        windows.saveSession(to: defaults)

        let again = restored()
        XCTAssertEqual(again.all.count, 2, "Empty windows are not saved")
        XCTAssertEqual(again.all.map(\.reader.ordinaryTabs.count), [1, 2])
        XCTAssertEqual(again.all[1].reader.currentGroup.name, "Study")
        XCTAssertEqual(again.all[1].window.frame.size, NSSize(width: 800, height: 600))
        for item in windows.all + again.all { item.window.orderOut(nil) }
    }

    func testWithoutReopeningOnlyNamedGroupsOfOtherWindowsReturn() throws {
        let windows = ReaderWindows()
        try addTab(to: windows.add())
        let second = windows.add()
        try addTab(to: second)
        second.reader.createGroup(named: "Study", withCurrentTabs: true)
        windows.saveSession(to: defaults)

        let again = restored(reopen: false)
        XCTAssertEqual(again.all.count, 1)
        XCTAssertTrue(again.all[0].reader.tabs.isEmpty)
        XCTAssertEqual(again.all[0].reader.namedGroups.map(\.name), ["Study"])
    }

    func testClosingAWindowKeepsItsNamedGroupsAndFreesIt() throws {
        let windows = ReaderWindows()
        let first = windows.add()
        first.reader.createGroup(named: "Study", withCurrentTabs: false)
        weak var closed: Reader?
        try autoreleasepool {
            let second = windows.add()
            closed = second.reader
            try addTab(to: second)
            second.reader.createGroup(named: "Study", withCurrentTabs: true)
            second.window.close()
        }
        XCTAssertEqual(windows.all.count, 1)
        XCTAssertEqual(first.reader.namedGroups.map(\.name), ["Study", "Study 2"])
        XCTAssertEqual(first.reader.namedGroups[1].tabs.count, 1)
        let deadline = Date().addingTimeInterval(3)
        while closed != nil, Date() < deadline { autoreleasepool { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) } }
        XCTAssertNil(closed, "A closed window must not stay in memory")
    }

    func testEveryWindowOffersTheSameGroupsAndShowsEachOnce() throws {
        let windows = ReaderWindows()
        let first = windows.add(), second = windows.add()
        try addTab(to: first)
        first.reader.createGroup(named: "Study", withCurrentTabs: true)
        let study = first.reader.currentGroup
        XCTAssertTrue(second.reader.namedGroups.first === study)

        second.reader.switchGroup(to: study)
        XCTAssertTrue(second.reader.currentGroup === second.reader.ordinaryTabs, "It is open in the first window")
        // A tab sent to the group shows up where the group is open.
        try addTab(to: second)
        second.reader.moveTab(try XCTUnwrap(second.reader.tab), to: study)
        XCTAssertEqual(first.reader.tabItems.count, 2)

        first.reader.switchGroup(to: first.reader.ordinaryTabs)
        second.reader.switchGroup(to: study)
        XCTAssertEqual(second.reader.tabs.count, 2)
        for item in windows.all { item.window.orderOut(nil) }
    }

    func testGroupsAreSavedOnceAndOldSessionsAreMerged() throws {
        let windows = ReaderWindows()
        try addTab(to: windows.add())
        let second = windows.add()
        try addTab(to: second)
        second.reader.createGroup(named: "Study", withCurrentTabs: true)
        windows.saveSession(to: defaults)
        var session = try XCTUnwrap(defaults.dictionary(forKey: "session"))
        XCTAssertEqual((session["groups"] as? [Any])?.count, 1)
        var records = try XCTUnwrap(session["windows"] as? [[String: Any]])
        XCTAssertNil(records[0]["groups"])
        XCTAssertEqual(restored().all[1].reader.tabs.count, 1)

        // Version 1.3 stored groups with each window, and two could have the same name.
        records[0]["groups"] = session["groups"]
        session["windows"] = records
        defaults.set(session, forKey: "session")
        let merged = restored()
        XCTAssertEqual(merged.all[0].reader.namedGroups.map(\.name), ["Study", "Study 2"])
        XCTAssertEqual(merged.all[1].reader.currentGroup.name, "Study 2")
        for item in windows.all + merged.all { item.window.orderOut(nil) }
    }

    func testTheLastWindowIsKeptForSaving() throws {
        let windows = ReaderWindows()
        let only = windows.add()
        try addTab(to: only)
        only.window.close()
        windows.saveSession(to: defaults)
        XCTAssertEqual((defaults.dictionary(forKey: "session")?["tabs"] as? [Any])?.count, 1)
    }
}
