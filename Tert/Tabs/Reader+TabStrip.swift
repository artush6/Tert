import AppKit

extension Reader {
    /// Build controls when the tabs or selection change. Resizing reuses these views.
    func updateTabs() {
        let oldItems = tabItems
        let oldAdd = add.frame.minX
        let isSameGroup = shownGroup === currentGroup
        shownGroup = currentGroup
        tabItems = tabs.map { TabItem(reader: self, tab: $0) }
        layoutTabItems(in: headerLayout.stripRoom, animated: isSameGroup)
        root.needsLayout = true
        root.layoutSubtreeIfNeeded()
        revealTab()
        refreshPanes()

        guard isSameGroup, !oldItems.isEmpty else { return oldItems.forEach { $0.remove() } }
        for old in oldItems {
            if tabItems.contains(where: { $0.id == old.id }) { old.remove() } else { old.leave() }
        }
        for item in tabItems {
            if let old = oldItems.first(where: { $0.id == item.id }) { item.glide(from: old) } else { item.appear() }
        }
        add.glide(from: oldAdd)
    }

    /// Each tab's frame in the strip. A split tab spans all of its titles.
    var tabFrames: [NSRect] { tabItems.map(\.frame) }

    func revealTab() {
        // If a split is wider than the viewport, prioritize the side being read.
        if selectedTabFrame.width > tabsView.bounds.width,
           let active = tabItems.first(where: \.isSelected)?.activeTitle {
            tabsView.reveal(active.frame)
        } else {
            tabsView.reveal(selectedTabFrame)
        }
    }

    func layoutTabItems(in room: CGFloat, animated: Bool) {
        builtStripRoom = room
        let gap = HeaderLayout.gap
        var share: CGFloat?
        if Preferences.tabBarStyle == .wide, !tabs.isEmpty {
            let usable = room - gap * CGFloat(tabs.count - 1)
            share = max(150, (usable / CGFloat(tabs.count)).rounded(.down))
        }

        var start: CGFloat = 0
        for item in tabItems {
            item.place(at: start, room: room, share: share)
            start = item.frame.maxX + gap
        }
        tabLine.setFrameSize(NSSize(width: max(0, start - gap), height: HeaderLayout.controlHeight))
        let selected = tabItems.first(where: \.isSelected)?.frame
        selectedTabFrame = selected ?? .zero
        slide(tabPill, to: selected, animated: animated)
    }

    func slide(_ view: Surface, to frame: NSRect?, animated: Bool) {
        guard let frame else {
            view.isHidden = true
            return
        }
        if animated && !view.isHidden && view.frame != .zero && !Motion.reduced {
            Motion.run(Motion.open) { view.animator().frame = frame }
        } else {
            view.frame = frame
            view.isHidden = false
        }
    }
}
