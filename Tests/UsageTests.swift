import XCTest
@testable import Tert

/// A made-up crash report in the shape macOS writes, with things in it that must never be sent.
private func crash(at time: Date = .now, flags: String = "") -> Data {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSS Z"
    return Data(#"""
{"app_name":"Demo","app_version":"1.6","bundleID":"test.demo","bug_type":"309","name":"Demo"}
{\#(flags)"captureTime":"\#(format.string(from: time))","procPath":"/Users/ada/Demo.app/Contents/MacOS/Demo","userID":501,"crashReporterKey":"SECRET",
 "exception":{"type":"EXC_BREAKPOINT","signal":"SIGTRAP","codes":"0x1"},"faultingThread":1,
 "asi":{"libswiftCore.dylib":["Fatal error: could not read diary.txt"]},
 "threads":[{"frames":[{"imageIndex":1,"imageOffset":7,"symbol":"idle"}]},
  {"frames":[{"imageIndex":1,"imageOffset":16,"symbol":"_assertionFailure"},{"imageIndex":2,"imageOffset":5,"symbol":"adaSymbol"},{"imageIndex":0,"imageOffset":4660},{"imageIndex":0,"imageOffset":9,"symbol":"main"}]}],
 "usedImages":[{"name":"Demo","path":"/Users/ada/Demo.app/Contents/MacOS/Demo"},{"name":"libswiftCore.dylib","path":"/usr/lib/swift/libswiftCore.dylib"},
  {"name":"adaClient.dylib","path":"/Users/ada/adaClient.dylib"}]}
"""#.utf8)
}

@MainActor
final class UsageTests: XCTestCase {
    func testACrashReportIsReducedToItsFunctions() {
        let report = CrashReport(crash(), bundleID: "test.demo")
        XCTAssertEqual(report?.kind, "EXC_BREAKPOINT")
        XCTAssertEqual(report?.signal, "SIGTRAP")
        XCTAssertEqual(report?.appVersion, "1.6")
        XCTAssertEqual(report?.frames.map(\.function), ["_assertionFailure", "other library", "Demo + 4660", "main"])
        XCTAssertEqual(report?.frames.map(\.isOwnCode), [false, false, true, true])
        XCTAssertTrue(CrashReport(crash(), bundleID: "other.app") == nil, "another app’s crash is ignored")
        XCTAssertTrue(CrashReport(Data("not a report".utf8), bundleID: "test.demo") == nil, "a broken file is ignored")
        for flag in ["isNonFatal", "isSimulated"] {
            XCTAssertTrue(CrashReport(crash(flags: "\"\(flag)\":1,"), bundleID: "test.demo") == nil, "not a real crash")
        }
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
        var duringSend: (() -> Void)?
        func open() -> UsageReporter {
            UsageReporter(defaults: defaults, bundleID: "test.demo", crashFolder: folder) { event in
                duringSend?()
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

        // A crash from before the answer isn't shared, also when its file was touched later.
        let old = folder.appending(path: "Demo-old.ips")
        try! crash(at: Date(timeIntervalSinceNow: -60)).write(to: old)
        try! FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 60)], ofItemAtPath: old.path)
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
        try! crash(at: Date(timeIntervalSinceNow: 60)).write(to: new)
        try! FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 120)], ofItemAtPath: new.path)
        let third = open()
        await third.sendNewCrashes()
        await third.sendNewCrashes()
        XCTAssertEqual(names().last, "$exception")
        XCTAssertEqual(sent.count, 4)
        XCTAssertEqual(Set(sent.map { $0["distinct_id"] as! String }).count, 1)
        XCTAssertTrue(sent.allSatisfy { JSONSerialization.isValidJSONObject($0) }, "every event can be sent")

        // Turned off: the anonymous number is forgotten, and nothing more is sent.
        // That includes a report that hadn't left yet, and another open copy of the app.
        let other = open()
        third.used(.split)
        third.setSharing(false)
        third.used(.tabGroup)
        other.used(.split)
        await settle()
        XCTAssertEqual(sent.count, 4)
        XCTAssertTrue(!open().isOn && !defaults.dictionaryRepresentation().values.contains { $0 as? String == sent[0]["distinct_id"] as? String }, "forgotten")
        XCTAssertTrue(defaults.object(forKey: "usageID") == nil, "no new number either")

        // Off and on again while a crash is on its way: the new answer's date stays.
        third.setSharing(true)
        await settle()
        duringSend = {
            duringSend = nil
            third.setSharing(false)
            third.setSharing(true)
        }
        await third.sendNewCrashes()
        await settle()
        XCTAssertTrue((defaults.object(forKey: "crashesSentUntil") as! Date) < Date(timeIntervalSinceNow: 30), "an old answer changes nothing")

        // The same from another open copy: what it still had waiting is dropped, and it can count again.
        let copy = open()
        var before = sent.count
        copy.used(.split)
        third.setSharing(false)
        third.setSharing(true)
        await settle()
        copy.used(.split)
        await settle()
        XCTAssertTrue(sent[before...].allSatisfy { $0["distinct_id"] as? String == defaults.string(forKey: "usageID") }, "only the new number")
        XCTAssertTrue(names()[before...].filter { $0 == "split" }.count == 1, "counted once, under the new answer")

        // An earlier crash that macOS wrote down later is still sent.
        await third.sendNewCrashes()
        before = sent.count
        let late = folder.appending(path: "Demo-late.ips")
        try! crash(at: Date(timeIntervalSinceNow: 30)).write(to: late)
        try! FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 180)], ofItemAtPath: late.path)
        await third.sendNewCrashes()
        XCTAssertTrue(sent.count == before + 1, "a late file isn't skipped")
    }
}
