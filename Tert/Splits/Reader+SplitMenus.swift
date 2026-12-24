import AppKit

/// The menu behind the split button and the one behind each pane's handle.
extension Reader {
    func splitMenu() -> NSMenu {
        let menu = NSMenu()
        guard let tab else { return menu }
        if tab.canSplit {
            menu.option("Split Right", symbol: "rectangle.righthalf.filled") { [weak self] in self?.addPane(at: .right) }
            menu.option("Split Below", symbol: "rectangle.bottomhalf.filled") { [weak self] in self?.addPane(at: .bottom) }
            menu.option("Open File in Split…", symbol: "folder") { [weak self] in self?.choose(placement: .split(.right)) }
            menu.addItem(.separator())
        }
        menu.addItem(.sectionHeader(title: "Layouts"))
        // A layout with fewer panes would have to close documents, so it isn't offered.
        for preset in SplitPreset.all where preset.arrangement.count >= tab.views.count {
            let current = preset.arrangement == tab.arrangement.evened()
            menu.option(preset.title, checked: current) { [weak self] in self?.arrange(preset.arrangement) }
            menu.items.last?.image = SplitIcon.image(preset.arrangement)
        }
        guard tab.isSplit else { return menu }
        menu.addItem(.separator())
        if tab.arrangement != tab.arrangement.evened() {
            menu.option("Make Sizes Equal", symbol: "equal") { [weak self] in self?.arrange(tab.arrangement.evened()) }
        }
        if tab.views.count == 2 {
            menu.option("Swap Sides", symbol: "arrow.left.arrow.right") { [weak self] in self?.swapPanes(0, 1) }
        }
        menu.option("Close Active Pane", symbol: "xmark") { [weak self] in self?.closePane(tab.active) }
        menu.option("Keep Only Active Pane", symbol: "rectangle") { [weak self] in self?.keepPane(tab.active) }
        return menu
    }

    /// Chooses the document for one pane, moves it or closes it.
    func paneMenu(_ side: Int) -> NSMenu {
        let menu = NSMenu()
        guard let tab, tab.views.indices.contains(side) else { return menu }
        save()
        var seen = Set<URL>()
        for position in tabs.flatMap(\.views) where seen.insert(position.book.url).inserted {
            menu.option(position.book.name, checked: position.book === tab.views[side].book) { [weak self] in
                self?.show(position, in: side)
            }
        }
        menu.addItem(.separator())
        menu.option("Open File Here…", symbol: "folder") { [weak self] in self?.choose(placement: .replace(side: side)) }
        guard tab.isSplit else { return menu }

        let others = NSMenu()
        for other in tab.views.indices where other != side {
            others.option("\(other + 1). \(tab.views[other].book.name)") { [weak self] in self?.swapPanes(side, other) }
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Swap With", action: nil, keyEquivalent: "").submenu = others
        menu.option("Move to New Tab", symbol: "plus.square.on.square") { [weak self] in self?.detachPane(side) }
        menu.option("Keep Only This Pane", symbol: "rectangle") { [weak self] in self?.keepPane(side) }
        menu.option("Close This Pane", symbol: "xmark") { [weak self] in self?.closePane(side) }
        return menu
    }

    /// Opens the pane's menu under its title in the tab strip.
    func showPaneMenu(_ side: Int) {
        let mouse = root.window?.mouseLocationOutsideOfEventStream ?? .zero
        let left = header.convert(mouse, from: nil).x
        paneMenu(side).popUp(positioning: nil, at: NSPoint(x: left, y: 44), in: header)
    }

    /// Replaces the document in one pane.
    func show(_ position: Position, in side: Int) {
        guard let tab, tab.views.indices.contains(side) else { return }
        save()
        tab.views[side] = position
        tab.active = side
        render()
    }

    func updateSplitButton() {
        divide.selected = tab?.isSplit == true
        let shape = (tab?.arrangement ?? .pane).evened()
        guard shownArrangement != shape else { return }
        shownArrangement = shape
        divide.image = SplitIcon.image(shape == .pane ? .columns(2) : shape)
    }
}
