import AppKit

/// The menu of a tab, and the ones under the Layout button and the zoom percentage.
extension Reader {
    func fillTabMenu(_ panel: MenuPanel, _ item: Tab) {
        let isShown = item === tab
        panel.addRow(isShown ? "Split" : "Show Beside Current Tab", symbol: "rectangle.split.2x1",
                     isEnabled: tab?.canSplit == true) { [weak self] in
            self?.addPane(isShown ? nil : item.views[item.active])
        }
        panel.addRow("Duplicate", symbol: "plus.square.on.square") { [weak self] in self?.duplicate(item) }
        panel.addRow("Move to Group", symbol: "rectangle.stack", note: "›", keepsOpen: true) { [weak self] in
            self?.turnMenu { [weak self] in self?.fillGroupDestinations($0, for: item) }
        }
        if let windows, !holdsOnly(item) {
            panel.addRow("Move to New Window", symbol: "macwindow") { [weak self] in
                if let self { windows.detach(item, from: self) }
            }
        }
        panel.addLine()
        panel.addRow("Close", symbol: "xmark", note: isShown ? "⌘W" : nil) { [weak self] in self?.close(item) }
        if tabs.count > 1 {
            panel.addRow("Close Others", symbol: "xmark.square") { [weak self] in
                self?.save()
                self?.tabs = [item]
                self?.select(item)
            }
        }
    }

    private func duplicate(_ item: Tab) {
        save()
        let copy = Tab(item.views[0].book)
        copy.views = item.views
        copy.active = item.active
        copy.arrangement = item.arrangement
        tabs.append(copy)
        select(copy)
    }

    func fillLayoutMenu(_ panel: MenuPanel) {
        let layouts = ReadingLayout.allCases.map { style in
            MenuTile(style.rawValue, picture: ReadingLayoutIcon.image(style), title: style.shortTitle,
                     isSelected: pane.style == style) { [weak self] in self?.layout(style) }
        }
        panel.addGrid(layouts, columns: 3, tileHeight: 76)
        panel.addLine()
        panel.addTitle("Space Between Pages")
        let gaps = Preferences.pageGaps.map { title, value in
            MenuTile(title, picture: nil, title: title, isSelected: value == Preferences.pageGap) { Preferences.pageGap = value }
        }
        panel.addGrid(gaps, columns: 3, tileHeight: MenuRow.height)
    }

    func fillZoomMenu(_ panel: MenuPanel) {
        panel.addRow("Fit Page", symbol: "rectangle.portrait", note: "⌘0", isSelected: pane.bestFit) { [weak self] in self?.zoom(0) }
        panel.addRow("Fit Width", symbol: "arrow.left.and.right", note: "⌘9") { [weak self] in self?.pane.fitWidth() }
        panel.addLine()
        let shown = Int((pdf.scaleFactor * 100).rounded())
        let steps = [50, 75, 100, 125, 150, 200].map { percent in
            MenuTile("\(percent)%", picture: nil, title: "\(percent)%", isSelected: percent == shown && !pane.bestFit) { [weak self] in
                guard let self else { return }
                self.closeMenu()
                self.pane.bestFit = false
                self.pdf.scaleFactor = CGFloat(percent) / 100
                self.pane.showScale()
            }
        }
        panel.addGrid(steps, columns: 3, tileHeight: MenuRow.height)
    }
}
