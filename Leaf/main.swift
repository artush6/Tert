import AppKit

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let reader = Reader()
    var window: NSWindow!
    var pending = [URL]()
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        window = NSWindow(contentRect: NSRect(x: 0,y: 0,width: 1080,height: 760),
                          styleMask: [.titled,.resizable,.closable,.miniaturizable,.fullSizeContentView],
                          backing: .buffered, defer: false)
        window.delegate = self
        window.acceptsMouseMovedEvents = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 660, height: 460)
        window.title = "Leaf"
        window.contentViewController = reader
        window.setContentSize(NSSize(width: 1080,height: 760))
        window.center()
        window.setFrameAutosaveName("Leaf.Reader")
        menus()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        reader.open(pending)
        pending.removeAll()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if window == nil { pending += urls }
        else { window.makeKeyAndOrderFront(nil); reader.open(urls) }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func windowDidEnterFullScreen(_ notification: Notification) {
        reader.full = true
        reader.hovering = false
        reader.sync()
    }
    func windowDidExitFullScreen(_ notification: Notification) {
        reader.full = false
        reader.hovering = false
        reader.sync()
    }
    func menus() {
        let bar = NSMenu()
        func menu(_ title: String) -> NSMenu {
            let m = NSMenu(title: title)
            bar.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = m
            return m
        }
        let app = menu("Leaf")
        app.addItem(withTitle: "About Leaf", action: #selector(NSApp.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Leaf", action: #selector(NSApp.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Leaf", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        let file = menu("File")
        let r = reader
        file.option("Open…","o") { r.choose() }
        file.option("Open in New Tab…","t") { r.choose() }
        file.option("Open in Split…","o",[.shift,.command]) { r.choose(beside: true) }
        file.option("Welcome to Leaf","n") { r.select(nil) }
        file.option("Clear Recent Documents") {
            NSDocumentController.shared.clearRecentDocuments(nil)
            r.welcome.reload()
        }
        file.addItem(.separator())
        file.option("Close Tab","w") { if let tab = r.tab { r.close(tab) } else { self.window.performClose(nil) } }
        file.option("Close Window","w",[.command,.shift]) { self.window.performClose(nil) }
        let edit = menu("Edit")
        for (title,key,sel) in [("Cut","x","cut:"),("Copy","c","copy:"),("Paste","v","paste:"),("Select All","a","selectAll:")] {
            edit.addItem(withTitle: title, action: Selector(sel), keyEquivalent: key)
        }
        edit.addItem(.separator())
        edit.option("Find…","f") { if r.finding { r.search.selectText(nil) } else { r.toggleFind() } }
        edit.option("Find Next","g") { r.find() }
        edit.option("Find Previous","g",[.command,.shift]) { r.find(backwards: true) }
        let view = menu("View")
        view.option("Toggle Thumbnails","1",[.command,.option]) { r.toggleThumbs() }
        view.option("Toggle Focus","f",[.command,.shift]) { r.toggleFocus() }
        view.option("Toggle Full Screen","f",[.command,.control]) { self.window.toggleFullScreen(nil) }
        view.addItem(.separator())
        view.option("Zoom In","=") { r.zoom(1) }
        view.option("Zoom Out","-") { r.zoom(-1) }
        view.option("Fit Page","0") { r.zoom(0) }
        view.option("Fit Width","9") { r.pane.fitWidth() }
        view.addItem(.separator())
        for style in ReadingLayout.allCases { view.option(style.rawValue) { r.layout(style) } }
        let go = menu("Go")
        go.option("Go to Page…","l") {
            if r.focused { r.toggleFocus() }
            if r.immersive { r.setHover(true) }
            r.number.selectText(nil)
        }
        go.option("Next Page","]") { r.pdf.goToNextPage(nil) }
        go.option("Previous Page","[") { r.pdf.goToPreviousPage(nil) }
        go.option("First Page") { r.pdf.goToFirstPage(nil) }
        go.option("Last Page") { r.pdf.goToLastPage(nil) }
        let win = menu("Window")
        win.option("Split or Keep Active Pane","d") { r.toggleSplit() }
        win.option("Split Right") { r.orient(true) }
        win.option("Split Below") { r.orient(false) }
        win.option("Switch Pane","`",[.control]) { r.activate(1-(r.tab?.active ?? 0)) }
        win.addItem(.separator())
        win.option("Next Tab","\t",.control) { r.cycle(1) }
        win.option("Previous Tab","\t",[.control,.shift]) { r.cycle(-1) }
        win.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.windowsMenu = win
        let help = menu("Help")
        help.option("First Pages") { r.sample() }
        NSApp.mainMenu = bar
    }
}

let app = NSApplication.shared
let delegate = App()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
