import AppKit

/// The menu under the Split button and the one behind each pane's handle.
extension Reader {
    func fillSplitMenu(_ panel: MenuPanel) {
        guard let tab else { return }
        let tiles = SplitPreset.all.map { preset in
            // A layout with fewer panes would have to close documents.
            MenuTile(preset.title, picture: SplitIcon.image(preset.arrangement, size: NSSize(width: 30, height: 22)),
                     isSelected: preset.arrangement == tab.arrangement.evened(),
                     isEnabled: preset.arrangement.count >= tab.views.count) { [weak self] in
                // Stays open, to try several.
                self?.arrange(preset.arrangement)
            }
        }
        panel.addGrid(tiles, columns: 5, tileHeight: 44)
        panel.addLine()
        panel.addRow("Open File in Split…", symbol: "folder", note: "⇧⌘O", isEnabled: tab.canSplit) { [weak self] in
            self?.choose(placement: .split(.right))
        }
        guard tab.isSplit else { return }
        if tab.arrangement != tab.arrangement.evened() {
            panel.addRow("Make Sizes Equal", symbol: "equal") { [weak self] in self?.arrange(tab.arrangement.evened()) }
        }
        panel.addRow("Keep Only This Pane", symbol: "rectangle.portrait", note: "⌘D") { [weak self] in self?.keepPane(tab.active) }
    }

    /// Chooses the document for one pane, moves it or closes it.
    func fillPaneMenu(_ panel: MenuPanel, _ side: Int) {
        guard let tab, tab.views.indices.contains(side) else { return }
        var seen = Set<URL>()
        for position in tabs.flatMap(\.views) where seen.insert(position.book.url).inserted {
            panel.addRow(position.book.title, isSelected: position.book === tab.views[side].book) { [weak self] in
                self?.show(position, in: side)
            }
        }
        panel.addRow("Open File Here…", symbol: "folder") { [weak self] in self?.choose(placement: .replace(side: side)) }
        guard tab.isSplit else { return }
        panel.addLine()
        for other in tab.views.indices where other != side {
            let title = tab.views.count == 2 ? "Swap Sides" : "Swap with \(tab.views[other].book.title)"
            panel.addRow(title, symbol: "arrow.left.arrow.right") { [weak self] in self?.swapPanes(side, other) }
        }
        panel.addRow("Move to New Tab", symbol: "plus.square.on.square") { [weak self] in self?.detachPane(side) }
        panel.addRow("Keep Only This Pane", symbol: "rectangle.portrait") { [weak self] in self?.keepPane(side) }
        panel.addRow("Close Pane", symbol: "xmark") { [weak self] in self?.closePane(side) }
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
        let shape = (tab?.arrangement ?? .pane).evened()
        guard shownArrangement != shape else { return }
        shownArrangement = shape
        divide.image = SplitIcon.image(shape == .pane ? .columns(2) : shape)
    }
}
