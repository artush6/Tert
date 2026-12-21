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
        updating = false
        attachSidebar()
        refresh()
    }

    /// Rebuilds the tab strip. Each document side is a title button; split tabs show two.
    /// The selection pill and the active-side marker persist and slide to their new place.
    func updateTabs() {
        tabLine.subviews.filter { $0 !== tabPill && $0 !== paneMarker }.forEach { $0.removeFromSuperview() }
        let room = stripRoom
        builtStripRoom = room
        let wide = Preferences.tabBarStyle == .wide
        let gap: CGFloat = 6
        // Wide: equal widths that fill the strip. Compact: each tab fits its title.
        // Either way, once tabs reach their minimum width the strip scrolls.
        let share = tabs.isEmpty ? room : ((room - gap * CGFloat(tabs.count - 1)) / CGFloat(tabs.count)).rounded(.down)
        var x: CGFloat = 0
        var selected = NSRect.zero
        var marker: NSRect?
        for t in tabs {
            let start = x
            let dual = t.views.count == 2
            let isSelected = t === tab
            for (i, state) in t.views.enumerated() {
                let active = isSelected && t.active == i
                let item = Button(nil, state.book.url.path)
                item.bounces = false
                item.cornerRadius = 14
                let style = NSMutableParagraphStyle()
                style.alignment = .center
                style.lineBreakMode = .byTruncatingMiddle
                let emphasis = isSelected && (active || !dual)
                item.attributedTitle = NSAttributedString(string: state.book.name, attributes: [
                    .font: NSFont.systemFont(ofSize: 12, weight: emphasis ? .medium : .regular),
                    .foregroundColor: emphasis ? NSColor.ink : NSColor.secondaryLabelColor,
                    .paragraphStyle: style])
                item.lineBreakMode = .byTruncatingMiddle
                let width: CGFloat
                if wide {
                    width = dual ? max(124, ((share - 1) / 2).rounded(.down)) : max(150, share)
                } else {
                    let text = item.attributedTitle.size().width
                    let cap = dual ? min(220, max(124, room / 2)) : min(260, max(150, room))
                    width = min(cap, max(dual ? 124 : 140, (text + 68).rounded()))
                }
                item.frame = NSRect(x: x, y: 0, width: width, height: 28)
                item.titleInset = 28
                item.selected = false
                item.invoke = { [weak self] in
                    guard let self else { return }
                    if self.tab !== t { t.active = i; self.select(t) }
                    else if dual { self.activate(i) }
                }
                item.context = { [weak self] in self?.tabMenu(t) ?? NSMenu() }

                let close = Button("xmark", dual ? "Close This Side" : "Close " + state.book.name) { [weak self] in
                    guard let self else { return }
                    if dual {
                        if self.tab !== t { self.select(t) }
                        self.merge(keeping: 1 - i)
                    } else { self.close(t) }
                }
                close.setIcon("xmark", size: 8.5, weight: .bold)
                close.contentTintColor = .secondaryLabelColor
                close.frame = NSRect(x: x + 8, y: 6, width: 16, height: 16)
                var extras = [close]
                if dual {
                    let pick = Button("chevron.down", "Choose Document for This Side") { [weak self] in
                        guard let self else { return }
                        if self.tab !== t { self.select(t) }
                        self.activate(i)
                        self.paneMenu(i)
                    }
                    pick.setIcon("chevron.down", size: 8.5, weight: .bold)
                    pick.contentTintColor = .secondaryLabelColor
                    pick.frame = NSRect(x: x + width - 24, y: 6, width: 16, height: 16)
                    extras.append(pick)
                    if active { marker = NSRect(x: x + width / 2 - 7, y: 24, width: 14, height: 2) }
                    if i == 0 {
                        let separator = Surface()
                        separator.fill = .separatorColor
                        separator.frame = NSRect(x: x + width, y: 8, width: 1, height: 12)
                        tabLine.addSubview(separator)
                    }
                }
                // Close and choose buttons show on the selected tab, and on others while hovered.
                for extra in extras { extra.alphaValue = isSelected ? 1 : 0 }
                item.hovered = { over in
                    for extra in extras { extra.transition(to: over || isSelected ? 1 : 0, duration: 0.12) }
                }
                tabLine.addSubview(item)
                extras.forEach { tabLine.addSubview($0) }
                x += width + (dual && i == 0 ? 1 : 0)
            }
            if isSelected { selected = NSRect(x: start, y: 0, width: x - start, height: 28) }
            x += gap
        }
        tabLine.frame = NSRect(x: 0, y: 0, width: max(0, x - gap), height: 28)
        slide(tabPill, to: selected == .zero ? nil : selected)
        slide(paneMarker, to: marker)
        root.needsLayout = true
        root.layoutSubtreeIfNeeded()
        tabsView.reveal(selected)
    }

    /// Moves a persistent strip view to `frame`, sliding when it was already showing.
    private func slide(_ view: Surface, to frame: NSRect?) {
        guard let frame else { view.isHidden = true; return }
        if view.isHidden || view.frame == .zero || Motion.reduced {
            view.frame = frame
            view.isHidden = false
            view.alphaValue = 1
        } else {
            Motion.run(Motion.standard) { view.animator().frame = frame }
        }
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
