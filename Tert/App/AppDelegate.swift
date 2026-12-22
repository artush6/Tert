import AppKit

/// Creates the single reader window and routes files opened from Finder into it.
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let reader = Reader()
    var window: NSWindow!
    var pending = [URL]()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 760),
                          styleMask: [.titled, .resizable, .closable, .miniaturizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.delegate = self
        window.acceptsMouseMovedEvents = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        // An empty unified toolbar makes the title bar 52 points tall, so the traffic lights
        // line up with the reader's floating header. The header draws its own controls.
        window.toolbar = NSToolbar(identifier: "Tert.Window")
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 660, height: 460)
        window.title = "Tert"
        window.contentViewController = reader
        window.setContentSize(NSSize(width: 1080, height: 760))
        window.center()
        // Kept from the app's old name (Leaf) so the saved window frame survives the rename.
        window.setFrameAutosaveName("Leaf.Reader")
        menus()
        Preferences.appearance.apply()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        let files = pending
        pending.removeAll()
        reader.restoreSession { [weak self] in
            guard let reader = self?.reader else { return }
            // A file that came back with the session is selected, not opened a second time.
            let fresh = files.filter { url in
                let path = url.standardizedFileURL.path
                guard let t = reader.tabs.first(where: { $0.views.contains { $0.book.url.standardizedFileURL.path == path } })
                else { return true }
                reader.select(t)
                return false
            }
            reader.open(fresh)
        }
    }

    func applicationWillTerminate(_ notification: Notification) { reader.saveSession() }

    func application(_ application: NSApplication, open urls: [URL]) {
        if window == nil { pending += urls }
        else { window.makeKeyAndOrderFront(nil); reader.open(urls) }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    // A display change can alter the backing scale without resizing the window.
    func windowDidChangeScreen(_ notification: Notification) {
        reader.root.needsLayout = true
    }

    func windowDidChangeBackingProperties(_ notification: Notification) {
        reader.root.needsLayout = true
    }

    func windowWillEnterFullScreen(_ notification: Notification) { window.toolbar?.isVisible = false }
    func windowDidEnterFullScreen(_ notification: Notification) {
        reader.full = true
        reader.hovering = false
        reader.sync()
    }
    func windowDidExitFullScreen(_ notification: Notification) {
        window.toolbar?.isVisible = true
        reader.full = false
        reader.hovering = false
        reader.sync()
    }
}
