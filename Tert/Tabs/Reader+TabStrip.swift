import AppKit

extension Reader {
    /// Build controls when the tabs or selection change. Resizing reuses these views.
    func updateTabs() {
        for view in tabLine.subviews where ![tabPill, paneMarker, dropMarker].contains(view) {
            view.removeFromSuperview()
        }
        tabItems = tabs.flatMap { tab in
            tab.views.indices.map { TabItem(reader: self, tab: tab, side: $0) }
        }
        layoutTabItems(in: headerLayout.stripRoom, animated: true)
        root.needsLayout = true
        root.layoutSubtreeIfNeeded()
        revealTab()
        refreshPanes()
    }

    /// Each tab's frame in the strip. A split tab spans both of its titles.
    var tabFrames: [NSRect] {
        var titles = tabItems.map(\.title.frame)[...]
        return tabs.map { tab in
            let sides = titles.prefix(tab.views.count)
            titles = titles.dropFirst(tab.views.count)
            return sides.reduce(NSRect.null) { $0.union($1) }
        }
    }

    func revealTab() {
        // If a split is wider than the viewport, prioritize the side being read.
        if selectedTabFrame.width > tabsView.bounds.width,
           let active = tabItems.first(where: { $0.active }) {
            tabsView.reveal(active.title.frame)
        } else {
            tabsView.reveal(selectedTabFrame)
        }
    }

    func layoutTabItems(in room: CGFloat, animated: Bool) {
        builtStripRoom = room
        let gap: CGFloat = 6
        var share: CGFloat?
        if Preferences.tabBarStyle == .wide, !tabs.isEmpty {
            let usable = room - gap * CGFloat(tabs.count - 1)
            share = (usable / CGFloat(tabs.count)).rounded(.down)
        }

        var start: CGFloat = 0
        var selected = NSRect.null
        var marker: NSRect?
        for item in tabItems {
            let width = item.width(room: room, equalShare: share)
            let frame = NSRect(x: start, y: 0, width: width, height: 28)
            item.place(in: frame)
            if item.selected { selected = selected.union(frame) }
            if item.active, item.picker != nil {
                marker = NSRect(x: frame.midX - 7, y: 24, width: 14, height: 2)
            }
            start = frame.maxX + (item.separator == nil ? gap : 1)
        }

        tabLine.setFrameSize(NSSize(width: max(0, start - gap), height: 28))
        selectedTabFrame = selected.isNull ? .zero : selected
        slide(tabPill, to: selected.isNull ? nil : selected, animated: animated)
        slide(paneMarker, to: marker, animated: animated)
    }

    func slide(_ view: Surface, to frame: NSRect?, animated: Bool) {
        guard let frame else {
            view.isHidden = true
            return
        }
        if animated && !view.isHidden && view.frame != .zero && !Motion.reduced {
            Motion.run(Motion.standard) { view.animator().frame = frame }
        } else {
            view.frame = frame
            view.isHidden = false
        }
    }
}
