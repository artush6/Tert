import AppKit
import PDFKit

extension Reader {
    func save() {
        guard let tab else { return }
        for i in tab.views.indices {
            tab.views[i] = panes[i].snapshot(tab.views[i].book)
        }
        let length = split.isVertical ? split.bounds.width : split.bounds.height
        if tab.views.count == 2, length > 0 {
            tab.fraction = (split.isVertical ? panes[0].frame.width : panes[0].frame.height) / length
        }
    }

    func select(_ newTab: Tab?) {
        if newTab !== tab { save() }
        if newTab == nil { lastTab = tab }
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
            if dual { split.setPosition((split.isVertical ? split.bounds.width : split.bounds.height)*tab.fraction, ofDividerAt: 0) }
            for i in tab.views.indices {
                panes[i].layoutSubtreeIfNeeded()
                panes[i].view.clearSelection()
                panes[i].display(tab.views[i])
            }
            root.window?.makeFirstResponder(pdf)
        }
        tabLine.appear()
        updating = false
        attachSidebar()
        refresh()
    }

    func updateTabs() {
        tabLine.subviews.forEach { $0.removeFromSuperview() }
        var x: CGFloat = 0
        var selected = NSRect.zero
        for t in tabs {
            let start = x
            let dual = t.views.count == 2
            let isSelected = t === tab
            let group = Surface()
            group.radius = 8
            group.fill = isSelected ? .labelColor.withAlphaComponent(0.067) : .clear
            tabLine.addSubview(group)
            for (i,state) in t.views.enumerated() {
                let item = Button(nil, state.book.url.path)
                item.title = state.book.name
                item.lineBreakMode = .byTruncatingMiddle
                let active = isSelected && t.active == i
                item.font = .systemFont(ofSize: 12, weight: active ? .semibold : .regular)
                item.contentTintColor = active ? .ink : .secondaryLabelColor
                let cap = dual ? min(215,max(126,(tabsView.bounds.width-8)/2)) : min(215,max(160,tabsView.bounds.width-8))
                let width = min(cap,max(130,item.intrinsicContentSize.width+(dual ? 65 : 42)))
                item.frame = NSRect(x: x+23, y: 1, width: width-(dual ? 49 : 32), height: 28)
                item.invoke = { [weak self] in
                    guard let self else { return }
                    if self.tab !== t { t.active = i; self.select(t) }
                    else if dual { self.activate(i) }
                }
                item.context = { [weak self] in self?.tabMenu(t) ?? NSMenu() }
                let close = Button("xmark", dual ? "Close Pane" : "Close "+state.book.name) { [weak self] in
                    guard let self else { return }
                    if dual {
                        if self.tab !== t { self.select(t) }
                        self.merge(keeping: 1-i)
                    } else { self.close(t) }
                }
                close.setIcon("xmark", size: 9)
                close.contentTintColor = .secondaryLabelColor
                close.frame = NSRect(x: x+3, y: 5, width: 20, height: 20)
                tabLine.addSubview(item)
                tabLine.addSubview(close)
                if dual {
                    let pick = Button("chevron.down","Choose Document for Pane") { [weak self] in
                        guard let self else { return }
                        if self.tab !== t { self.select(t) }
                        self.activate(i)
                        self.paneMenu(i)
                    }
                    pick.setIcon("chevron.down",size: 9)
                    pick.frame = NSRect(x: x+width-24,y: 5,width: 20,height: 20)
                    tabLine.addSubview(pick)
                    if active {
                        let underline = Surface()
                        underline.fill = .ink
                        underline.frame = NSRect(x: x+16,y: 28,width: width-32,height: 2)
                        tabLine.addSubview(underline)
                    }
                    if i == 0 {
                        let separator = Surface()
                        separator.fill = .separatorColor
                        separator.frame = NSRect(x: x+width-1,y: 6,width: 1,height: 18)
                        tabLine.addSubview(separator)
                    }
                }
                x += width
            }
            group.frame = NSRect(x: start,y: 0,width: x-start,height: 30)
            if isSelected { selected = group.frame }
            x += 5
        }
        tabLine.frame = NSRect(x: 0, y: 0, width: x, height: 30)
        root.needsLayout = true
        root.layoutSubtreeIfNeeded()
        tabsView.reveal(selected)
    }

    func close(_ t: Tab) {
        guard let index = tabs.firstIndex(where: { $0 === t }) else { return }
        tabs.remove(at: index)
        if tab === t { select(tabs.isEmpty ? nil : tabs[min(index,tabs.count-1)]) }
        else { updateTabs() }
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
        m.option(t === tab ? "Split This Document" : "Show Beside Current Tab") { [weak self] in
            self?.showBeside(t === self?.tab ? nil : t.views[t.active])
        }
        m.option("Duplicate Tab") { [weak self] in
            self?.save()
            let copy = Tab(t.views[0].book)
            copy.views = t.views
            copy.active = t.active
            copy.sideBySide = t.sideBySide
            copy.fraction = t.fraction
            self?.tabs.append(copy)
            self?.select(copy)
        }
        if t !== tabs.first { m.option("Move Left") { [weak self] in self?.move(t,-1) } }
        if t !== tabs.last { m.option("Move Right") { [weak self] in self?.move(t,1) } }
        m.addItem(.separator())
        m.option("Close Tab") { [weak self] in self?.close(t) }
        m.option("Close Other Tabs") { [weak self] in self?.save(); self?.tabs = [t]; self?.select(t) }
        return m
    }

    func toggleSplit() {
        guard let tab else { return }
        if tab.views.count == 2 { merge(keeping: tab.active) }
        else { showBeside(nil) }
    }
    func showBeside(_ other: Position?, vertical: Bool = true) {
        guard let tab else { return }
        save()
        let main = tab.views[tab.active]
        tab.views = [main,other ?? main]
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
    func merge(keeping i: Int) {
        guard let tab, tab.views.count == 2 else { return }
        save()
        tab.views = [tab.views[i]]
        tab.active = 0
        render()
    }
    func splitMenu() -> NSMenu {
        let m = NSMenu()
        m.option("Split Right") { [weak self] in self?.orient(true) }
        m.option("Split Below") { [weak self] in self?.orient(false) }
        m.option("Open File in Split…") { [weak self] in self?.choose(beside: true) }
        if tab?.views.count == 2 {
            m.option("Swap Panes") { [weak self] in
                guard let self, let tab = self.tab else { return }
                self.save()
                tab.views.swapAt(0,1)
                tab.active = 1-tab.active
                self.render()
            }
            m.option("Keep Active Pane") { [weak self] in self?.toggleSplit() }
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
        m.option("Open File Here…") { [weak self] in self?.choose(replace: i) }
        m.popUp(positioning: nil, at: NSPoint(x: header.convert(root.window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil).x,y: 44), in: header)
    }
    func modeMenu() {
        let m = NSMenu()
        for style in ReadingLayout.allCases {
            m.option(style.rawValue, checked: pane.style == style) { [weak self] in self?.layout(style) }
        }
        m.addItem(.separator())
        m.option("Fit Page") { [weak self] in self?.zoom(0) }
        m.option("Fit Width") { [weak self] in self?.pane.fitWidth() }
        let spacing = NSMenu()
        for (title,value) in [("Narrow",CGFloat(8)),("Regular",24),("Wide",48)] {
            spacing.option(title,checked: value == pdf.pageBreakMargins.top*2) { [weak self] in
                guard let self else { return }
                UserDefaults.standard.set(value,forKey:"pageGap")
                for p in self.panes {
                    p.setGap(value)
                    if p.bestFit { p.fitPage() }
                }
            }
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
