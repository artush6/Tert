import AppKit

/// Launches and quits the app, and routes files opened from Finder into the front window.
final class App: NSObject, NSApplicationDelegate {
    let windows = ReaderWindows()
    /// Files Finder handed over before the first window existed.
    private var pending = [URL]()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        let first = windows.add()
        first.rememberFrame()
        menus()
        Preferences.appearance.apply()
        first.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        ReadingHistory.shared.adoptEarlierFiles(recent: NSDocumentController.shared.recentDocumentURLs,
                                                session: UserDefaults.standard.dictionary(forKey: "session") ?? [:])
        first.reader.library.reload()
        let files = pending
        pending.removeAll()
        windows.restoreSession { [weak self] in self?.openAfterRestore(files) }
        UpdateChecker.shared.start()
        UsageReporter.shared.start()
        // After launch has finished: the question waits for an answer.
        DispatchQueue.main.async { UsagePrompt.askIfNeeded() }
    }

    /// A file that came back with the session is selected, not opened a second time.
    private func openAfterRestore(_ files: [URL]) {
        let fresh = files.filter { url in
            let path = url.standardizedFileURL.path
            for item in windows.all {
                let match = item.reader.tabs.first { tab in
                    tab.views.contains { $0.book.url.standardizedFileURL.path == path }
                }
                guard let match else { continue }
                item.reader.select(match)
                item.window.makeKeyAndOrderFront(nil)
                return false
            }
            return true
        }
        windows.current?.reader.open(fresh)
    }

    func applicationWillTerminate(_ notification: Notification) { windows.saveSession() }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let target = windows.current else {
            pending += urls
            return
        }
        target.window.makeKeyAndOrderFront(nil)
        target.reader.open(urls)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
