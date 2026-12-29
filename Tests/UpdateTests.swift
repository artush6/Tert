import AppKit
import XCTest
@testable import Tert

/// Comparing versions, reading the published one, and what stays on offer. Nothing here uses the network.
@MainActor
final class UpdateTests: XCTestCase {
    private var store: UserDefaults!
    private var suite = ""

    override func setUp() async throws {
        suite = "Tert.UpdateTests." + UUID().uuidString
        store = UserDefaults(suiteName: suite)
    }
    override func tearDown() async throws { store.removePersistentDomain(forName: suite) }

    private func plist(_ version: String) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleShortVersionString": version], format: .xml, options: 0)
    }

    private func checker(_ current: String = "1.4.0", publishes version: String = "1.4.0", code: Int = 200) throws -> UpdateChecker {
        let data = try plist(version)
        return UpdateChecker(store: store, currentVersion: current) { request in
            (data, HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        }
    }

    func testVersionsCompareByNumber() throws {
        func version(_ text: String) throws -> AppVersion { try XCTUnwrap(AppVersion(text)) }
        XCTAssertGreaterThan(try version("1.10"), try version("1.9"))
        XCTAssertGreaterThan(try version("2.0"), try version("1.99.9"))
        XCTAssertGreaterThan(try version("1.4.1"), try version("1.4"))
        XCTAssertEqual(try version("1.4"), try version("1.4.0"))
        XCTAssertNil(AppVersion("$(MARKETING_VERSION)"))
        XCTAssertNil(AppVersion(""))
    }

    func testReadsOnlyAUsableVersion() throws {
        XCTAssertEqual(AppVersion.text(fromPlist: try plist(" 1.5 ")), "1.5")
        XCTAssertNil(AppVersion.text(fromPlist: try plist("$(MARKETING_VERSION)")))
        XCTAssertNil(AppVersion.text(fromPlist: Data("<html>Not found</html>".utf8)))
    }

    func testOffersANewerVersionAndRemembersIt() async throws {
        let updates = try checker(publishes: "1.5.0")
        XCTAssertTrue(updates.isDue())
        await updates.check()
        XCTAssertEqual(updates.newVersion, "1.5.0")
        XCTAssertFalse(updates.isDue())
        XCTAssertTrue(updates.isDue(at: Date().addingTimeInterval(25 * 60 * 60)))
        XCTAssertEqual(try checker().newVersion, "1.5.0", "Still offered after a relaunch")
        XCTAssertNil(try checker("1.5.0").newVersion, "Forgotten once it is installed")
    }

    func testTheSameVersionIsUpToDate() async throws {
        let updates = try checker()
        await updates.check()
        XCTAssertEqual(updates.status, .upToDate)
        XCTAssertNil(updates.newVersion)
    }

    func testAFailedCheckKeepsTheOffer() async throws {
        store.set("1.5.0", forKey: "latestVersion")
        let updates = try checker(code: 404)
        await updates.check()
        XCTAssertEqual(updates.status, .failed)
        XCTAssertEqual(updates.newVersion, "1.5.0")
        XCTAssertNil(updates.lastChecked, "It tries again at the next tick")
    }

    /// The published file has to hold a plain number, and the app has to be built with the same one.
    func testTheAppCarriesAPlainVersion() throws {
        let version = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Tert/Resources/Info.plist")
        XCTAssertEqual(AppVersion.text(fromPlist: try Data(contentsOf: source)), version)
    }

    func testTheUpdateButtonTakesTheEndOfTheHeader() throws {
        let without = HeaderLayout(width: 1100, leadingInset: 87, backingScale: 2)
        let with = HeaderLayout(width: 1100, leadingInset: 87, showsUpdate: true, backingScale: 2)
        XCTAssertNil(without.update)
        let update = try XCTUnwrap(with.update)
        XCTAssertEqual(update.maxX, without.actions.maxX)
        XCTAssertEqual(with.actions.maxX + HeaderLayout.gap, update.minX)
        XCTAssertFalse(with.tabs.intersects(with.actions))
    }
}
