import XCTest
@testable import Tert

/// A made-up crash report in the shape macOS writes, with things in it that must never be sent.
private let crash = #"""
{"app_name":"Demo","app_version":"1.6","bundleID":"test.demo","bug_type":"309","name":"Demo"}
{"procPath":"/Users/ada/Demo.app/Contents/MacOS/Demo","userID":501,"crashReporterKey":"SECRET",
 "exception":{"type":"EXC_BREAKPOINT","signal":"SIGTRAP","codes":"0x1"},"faultingThread":1,
 "asi":{"libswiftCore.dylib":["Fatal error: could not read diary.txt"]},
 "threads":[{"frames":[{"imageIndex":1,"imageOffset":7,"symbol":"idle"}]},
  {"frames":[{"imageIndex":1,"imageOffset":16,"symbol":"_assertionFailure"},{"imageIndex":0,"imageOffset":4660},{"imageIndex":0,"imageOffset":9,"symbol":"main"}]}],
 "usedImages":[{"name":"Demo","path":"/Users/ada/Demo.app/Contents/MacOS/Demo"},{"name":"libswiftCore.dylib","path":"/usr/lib/swift/libswiftCore.dylib"}]}
"""#

@MainActor
final class UsageTests: XCTestCase {
    func testACrashReportIsReducedToItsFunctions() {
        let report = CrashReport(Data(crash.utf8), bundleID: "test.demo", date: .now)
        XCTAssertEqual(report?.kind, "EXC_BREAKPOINT")
        XCTAssertEqual(report?.signal, "SIGTRAP")
        XCTAssertEqual(report?.appVersion, "1.6")
        XCTAssertEqual(report?.frames.map(\.function), ["_assertionFailure", "Demo + 4660", "main"])
        XCTAssertEqual(report?.frames.map(\.isOwnCode), [false, true, true])
        XCTAssertTrue(CrashReport(Data(crash.utf8), bundleID: "other.app", date: .now) == nil, "another app’s crash is ignored")
        XCTAssertTrue(CrashReport(Data("not a report".utf8), bundleID: "test.demo", date: .now) == nil, "a broken file is ignored")
        let sentCrash = String(decoding: try! JSONSerialization.data(withJSONObject: report!.properties), as: UTF8.self)
        for secret in ["ada", "diary", "SECRET", "501"] { XCTAssertTrue(!sentCrash.contains(secret), "a crash never says \(secret)") }
        let stack = ((report!.properties["$exception_list"] as! [[String: Any]])[0]["stacktrace"] as! [String: Any])["frames"] as! [[String: Any]]
        XCTAssertEqual(stack.last?["function"] as? String, "_assertionFailure")
    }

    func testSharingStartsWithAYesAndEndsWithANo() async {
        let suite = "UsageTests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let folder = FileManager.default.temporaryDirectory.appending(path: suite)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        var sent: [[String: Any]] = []
        var online = true
        func open() -> UsageReporter {
            UsageReporter(defaults: defaults, bundleID: "test.demo", crashFolder: folder) { event in
                if online { sent.append(event) }
                return online
            }
        }
        func names() -> [String] {
            sent.map { event in (event["properties"] as! [String: Any])["feature"] as? String ?? event["event"] as! String }
        }
        func settle() async { try? await Task.sleep(for: .milliseconds(30)) }

        // Nothing is sent before the answer.
        let first = open()
        first.used(.openFile)
        await settle()
        XCTAssertTrue(!first.isOn && !first.shouldAsk && sent.isEmpty, "off until asked")
        let second = open()

        // A crash from before the answer isn't shared.
        let old = folder.appending(path: "Demo-old.ips")
        try! Data(crash.utf8).write(to: old)
        try! FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: old.path)
        second.setSharing(true)
        second.used(.openFile)
        second.used(.openFile)
        await settle()
        second.used(.openFile)
        await second.sendNewCrashes()
        await settle()
        XCTAssertEqual(names(), ["app_used", "open_file"])

        // No connection: tried again the next time.
        online = false
        second.used(.tabGroup)
        await settle()
        online = true
        second.used(.tabGroup)
        await settle()
        XCTAssertEqual(names(), ["app_used", "open_file", "tab_group"])

        // A new crash is sent once, on the next launch too.
        let new = folder.appending(path: "Demo-new.ips")
        try! Data(crash.utf8).write(to: new)
        try! FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: new.path)
        let third = open()
        await third.sendNewCrashes()
        await third.sendNewCrashes()
        XCTAssertEqual(names().last, "$exception")
        XCTAssertEqual(sent.count, 4)
        XCTAssertEqual(Set(sent.map { $0["distinct_id"] as! String }).count, 1)
        XCTAssertTrue(sent.allSatisfy { JSONSerialization.isValidJSONObject($0) }, "every event can be sent")

        // Turned off: the anonymous number is forgotten, and nothing more is sent.
        third.setSharing(false)
        third.used(.tabGroup)
        await settle()
        XCTAssertEqual(sent.count, 4)
        XCTAssertTrue(!open().isOn && !defaults.dictionaryRepresentation().values.contains { $0 as? String == sent[0]["distinct_id"] as? String }, "forgotten")
    }
}
