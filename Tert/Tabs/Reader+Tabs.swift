import AppKit
import PDFKit

extension Reader {
    private var splitLength: CGFloat {
        split.isVertical ? split.bounds.width : split.bounds.height
    }

    func save() {
        guard let tab else { return }
        for index in tab.views.indices {
            let book = tab.views[index].book
            tab.views[index] = panes[index].snapshot(book)
        }
        if tab.views.count == 2, splitLength > 0 {
            let first = panes[0].frame
            let length = split.isVertical ? first.width : first.height
            tab.fraction = length / splitLength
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
        let dual = tab?.views.count == 2
        if !dual {
            panes[1].view.document = nil
            panes[1].removeFromSuperview()
        } else if panes[1].superview == nil { split.addArrangedSubview(panes[1]) }
        split.isVertical = tab?.sideBySide ?? true
        if tab == nil { panes[0].view.document = nil }
        updateTabs()
        sync()
        split.adjustSubviews()
        if let tab {
            if dual {
                let divider = splitLength * tab.fraction
                split.setPosition(divider, ofDividerAt: 0)
            }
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
            self?.showBeside(t === self?.tab ? nil : t.views[t.active])
        }
        m.option("Duplicate Tab", symbol: "plus.square.on.square") { [weak self] in
            self?.save()
            let copy = Tab(t.views[0].book)
            copy.views = t.views
            copy.active = t.active
            copy.sideBySide = t.sideBySide
            copy.fraction = t.fraction
            self?.tabs.append(copy)
            self?.select(copy)
        }
        addGroupDestinations(to: m, for: t)
        if t !== tabs.first { m.option("Move Left", symbol: "arrow.left") { [weak self] in self?.move(t,-1) } }
        if t !== tabs.last { m.option("Move Right", symbol: "arrow.right") { [weak self] in self?.move(t,1) } }
        m.addItem(.separator())
        m.option("Close Tab", symbol: "xmark") { [weak self] in self?.close(t) }
        m.option("Close Other Tabs", symbol: "xmark.square") { [weak self] in self?.save(); self?.tabs = [t]; self?.select(t) }
        return m
    }

    func toggleSplit() {
        guard let tab else { return }
        if tab.views.count == 2 { merge(keeping: tab.active) }
        else { showBeside(nil) }
    }

    /// A missing second document means two independent views of the current one.
    func showBeside(_ other: Position?, vertical: Bool = true) {
        guard let tab else { return }
        save()
        let current = tab.views[tab.active]
        tab.views = [current, other ?? current]
        tab.active = 1
        tab.sideBySide = vertical
        tab.fraction = 0.5
        render()
    }
    func orient(_ vertical: Bool) {
        guard let tab else { return }
        if tab.views.count == 1 { showBeside(nil, vertical: vertical); return }
        save()
        tab.sideBySide = vertical
        tab.fraction = 0.5
        render()
    }

    /// End the split without closing the tab or losing the chosen reading position.
    func merge(keeping index: Int) {
        guard let tab, tab.views.count == 2, tab.views.indices.contains(index) else { return }
        save()
        tab.views = [tab.views[index]]
        tab.active = 0
        render()
    }
    func splitMenu() -> NSMenu {
        let m = NSMenu()
        m.option("Split Right", symbol: "rectangle.split.2x1") { [weak self] in self?.orient(true) }
        m.option("Split Below", symbol: "rectangle.split.1x2") { [weak self] in self?.orient(false) }
        m.option("Open File in Split…", symbol: "folder") { [weak self] in self?.choose(beside: true) }
        if tab?.views.count == 2 {
            m.option("Swap Sides", symbol: "arrow.left.arrow.right") { [weak self] in
                guard let self, let tab = self.tab else { return }
                self.save()
                tab.views.swapAt(0,1)
                tab.active = 1-tab.active
                self.render()
            }
            m.option("Keep Active Side", symbol: "rectangle") { [weak self] in self?.toggleSplit() }
        }
        return m
    }
    func paneMenu(_ i: Int) {
        guard let tab else { return }
        save()
        let m = NSMenu()
        var seen = Set<URL>()
        for position in tabs.flatMap(\.views) where seen.insert(position.book.url).inserted {
            m.option(position.book.name, checked: position.book === tab.views[i].book) { [weak self] in
                tab.views[i] = position
                tab.active = i
                self?.render()
            }
        }
        m.addItem(.separator())
        m.option("Open File Here…", symbol: "folder") { [weak self] in self?.choose(replace: i) }
        m.popUp(positioning: nil, at: NSPoint(x: header.convert(root.window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil).x,y: 44), in: header)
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
