import AppKit

/// The menu bar. Every command calls into the front window's reader; shortcuts are listed in the README.
extension App {
    func menus() {
        let bar = NSMenu()
        func menu(_ title: String) -> NSMenu {
            let m = NSMenu(title: title)
            bar.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = m
            return m
        }
        let app = menu("Tert")
        app.addItem(withTitle: "About Tert", action: #selector(NSApp.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.option("Settings…", ",") { SettingsWindowController.shared.show() }
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Tert", action: #selector(NSApp.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Tert", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        let file = menu("File")
        // Looked up on each use, so a command acts on the window in front.
        var r: Reader { windows.current!.reader }
        var window: NSWindow { windows.current!.window }
        file.option("New Window","n",[.command,.shift]) { self.windows.openEmpty() }
        file.option("Open…","o") { r.choose() }
        file.option("Open in New Tab…","t") { r.choose() }
        file.option("Open in Split…","o",[.shift,.command]) { r.choose(placement: .split(.right)) }
        file.option("Welcome to Tert","n") { r.select(nil) }
        file.option("Clear Recent Documents") {
            NSDocumentController.shared.clearRecentDocuments(nil)
            r.welcome.reload()
        }
        file.addItem(.separator())
        file.option("Close Tab","w") { if let tab = r.tab { r.close(tab) } else { window.performClose(nil) } }
        file.option("Close Window","w",[.command,.shift]) { window.performClose(nil) }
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
        view.option("Toggle Full Screen","f",[.command,.control]) { window.toggleFullScreen(nil) }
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
        win.option("Split Right") { r.addPane(at: .right) }
        win.option("Split Below") { r.addPane(at: .bottom) }
        win.option("Switch Pane","`",[.control]) { r.activateNextPane() }
        win.addItem(.separator())
        win.option("Move Tab to New Window") { if let tab = r.tab { self.windows.detach(tab, from: r) } }
        win.option("Next Tab","\t",.control) { r.cycle(1) }
        win.option("Previous Tab","\t",[.control,.shift]) { r.cycle(-1) }
        win.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.windowsMenu = win
        let help = menu("Help")
        help.option("First Pages") { r.sample() }
        NSApp.mainMenu = bar
    }
}
