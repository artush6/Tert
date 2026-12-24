import AppKit
import PDFKit

extension Reader {
    func save() {
        guard let tab else { return }
        for index in tab.views.indices {
            let book = tab.views[index].book
            tab.views[index] = panes[index].snapshot(book)
        }
    }

    func select(_ newTab: Tab?) {
        if newTab !== tab { save() }
        if let newTab { currentGroup.selected = newTab }
        tab = newTab
        render()
    }

    func render() {
        updating = true
        let count = tab?.views.count ?? 0
        preparePanes(count)
        for unused in panes.dropFirst(count) { unused.view.document = nil }
        split.show(Array(panes.prefix(max(1, count))), arrangement: tab?.arrangement ?? .pane)
        updateTabs()
        sync()
        if let tab {
            for (index, position) in tab.views.enumerated() {
                let pane = panes[index]
                pane.layoutSubtreeIfNeeded()
                pane.view.clearSelection()
                pane.display(position)
            }
            root.window?.makeFirstResponder(pdf)
        }
        updating = false
        attachSidebar()
        refresh()
    }

    func close(_ item: Tab) {
        guard let index = tabs.firstIndex(where: { $0 === item }) else { return }
        tabs.remove(at: index)
        if tab !== item {
            updateTabs()
        } else if tabs.isEmpty {
            select(nil)
        } else {
            let nextIndex = min(index, tabs.count - 1)
            select(tabs[nextIndex])
        }
    }

    func cycle(_ step: Int) {
        guard let index = tabs.firstIndex(where: { $0 === tab }), tabs.count > 1 else { return }
        select(tabs[(index+step+tabs.count) % tabs.count])
    }

    func move(_ t: Tab, _ step: Int) {
        guard let index = tabs.firstIndex(where: { $0 === t }), tabs.indices.contains(index+step) else { return }
        tabs.swapAt(index,index+step)
        updateTabs()
    }

    func tabMenu(_ t: Tab) -> NSMenu {
        let m = NSMenu()
        m.option(t === tab ? "Split This Document" : "Show Beside Current Tab", symbol: "rectangle.split.2x1") { [weak self] in
            self?.addPane(t === self?.tab ? nil : t.views[t.active])
        }
        m.option("Duplicate Tab", symbol: "plus.square.on.square") { [weak self] in
            self?.save()
            let copy = Tab(t.views[0].book)
            copy.views = t.views
            copy.active = t.active
            copy.arrangement = t.arrangement
            self?.tabs.append(copy)
            self?.select(copy)
        }
        addGroupDestinations(to: m, for: t)
        if t !== tabs.first { m.option("Move Left", symbol: "arrow.left") { [weak self] in self?.move(t,-1) } }
        if t !== tabs.last { m.option("Move Right", symbol: "arrow.right") { [weak self] in self?.move(t,1) } }
        if let windows, !holdsOnly(t) {
            m.option("Move to New Window", symbol: "macwindow.badge.plus") { [weak self] in
                if let self { windows.detach(t, from: self) }
            }
        }
        m.addItem(.separator())
        m.option("Close Tab", symbol: "xmark") { [weak self] in self?.close(t) }
        m.option("Close Other Tabs", symbol: "xmark.square") { [weak self] in self?.save(); self?.tabs = [t]; self?.select(t) }
        return m
    }

    func modeMenu() {
        let m = NSMenu()
        for style in ReadingLayout.allCases {
            m.option(style.rawValue, checked: pane.style == style, symbol: style.symbol) { [weak self] in self?.layout(style) }
        }
        m.addItem(.separator())
        m.option("Fit Page", symbol: "arrow.down.right.and.arrow.up.left") { [weak self] in self?.zoom(0) }
        m.option("Fit Width", symbol: "arrow.left.and.right") { [weak self] in self?.pane.fitWidth() }
        let spacing = NSMenu()
        for (title, value) in Preferences.pageGaps {
            spacing.option(title, checked: value == Preferences.pageGap) { Preferences.pageGap = value }
        }
        m.addItem(withTitle:"Page Spacing",action:nil,keyEquivalent:"").submenu = spacing
        m.show(mode)
    }
    func layout(_ style: ReadingLayout) {
        guard let tab else { return }
        save()
        var state = tab.views[tab.active]
        state.style = style
        state.point = nil
        state.index = pane.pageIndex
        state.zoom = nil
        tab.views[tab.active] = state
        pane.display(state)
        refresh()
    }
    func scaleMenu() {
        let m = NSMenu()
        m.option("Fit Page", checked: pane.bestFit) { [weak self] in self?.zoom(0) }
        m.option("Fit Width") { [weak self] in self?.pane.fitWidth() }
        for pct in [50,75,100,125,150,200,300] {
            m.option("\(pct)%") { [weak self] in self?.pane.bestFit = false; self?.pdf.scaleFactor = CGFloat(pct)/100; self?.pane.showScale() }
        }
        m.show(scale)
    }
}
