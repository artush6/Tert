import AppKit

/// Adding, moving and closing the panes of the current tab. Every change saves the reading
/// positions first, because `render()` loads the panes from the tab again.
extension Reader {
    /// The panes on screen, in the tab's order.
    var visiblePanes: ArraySlice<Pane> { panes.prefix(tab?.views.count ?? 0) }

    func setUpSplit() {
        split.rearranged = { [weak self] in self?.tab?.arrangement = $0 }
        split.placed = { [weak self] in
            guard let self else { return }
            self.applyInsets()
            // A dragged divider moves them. The side bar's own slide takes them along.
            if !self.isSliding { self.placePageTools(in: self.split.frame, below: self.immersive ? 0 : Self.barHeight) }
        }
        preparePanes(2)
    }

    /// Panes are created when first needed and then reused by every tab.
    func preparePanes(_ count: Int) {
        while panes.count < count {
            let pane = Pane()
            for event in [Notification.Name.PDFViewPageChanged, .PDFViewScaleChanged] {
                NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: event, object: pane.view)
            }
            pane.view.scrolled = { [weak self, weak pane] in
                if let self, pane === self.pane { self.followPages() }
            }
            pane.view.scrolledByHand = { [weak pane] in pane?.heldEntry = nil }
            connectControls(of: pane)
            panes.append(pane)
        }
    }

    private func connectControls(of pane: Pane) {
        // Look the number up at click time. It changes when panes move.
        func act(_ action: @escaping (Reader, Int) -> Void) -> () -> Void {
            { [weak self, weak pane] in
                guard let self, let pane, let side = self.visiblePanes.firstIndex(of: pane) else { return }
                action(self, side)
            }
        }
        let controls = pane.controls
        controls.splitRight.invoke = act { $0.addPane(at: .right, of: $1) }
        controls.splitBelow.invoke = act { $0.addPane(at: .bottom, of: $1) }
        controls.close.invoke = act { $0.closePane($1) }
        controls.handle.invoke = act { [weak pane] reader, side in
            guard let pane else { return }
            reader.save()
            reader.toggleMenu(under: pane.controls.handle, width: 256) { [weak reader] in reader?.fillPaneMenu($0, side) }
        }
        controls.handle.cargo = { [weak self, weak pane] in
            guard let self, let pane, let side = self.visiblePanes.firstIndex(of: pane) else { return nil }
            return .init(type: DropPayload.paneType, value: String(side), image: pane.dragImage())
        }
        controls.handle.droppedAway = { [weak self, weak pane] point in
            guard let self, let pane, let side = self.visiblePanes.firstIndex(of: pane) else { return }
            self.detachPane(side)
            if let tab = self.tab { self.windows?.detach(tab, from: self, at: point) }
        }
    }

    /// In a split, the panes show their buttons.
    func refreshPanes() {
        for pane in visiblePanes { pane.isManaged = visiblePanes.count > 1 }
    }

    func activateNextPane() {
        guard let tab else { return }
        activate((tab.active + 1) % tab.views.count)
    }

    // MARK: Changing the current tab

    private func change(_ edit: (Tab) -> Void) {
        guard let tab else { return }
        save()
        Motion.crossfade(split)
        edit(tab)
        render()
    }

    /// Adds a pane beside another one, by default the active one.
    /// No document means a second, independent view of the one being split.
    func addPane(_ position: Position? = nil, at edge: SplitEdge = .right, of side: Int? = nil) {
        guard let tab, tab.canSplit else { NSSound.beep(); return }
        change { tab in
            let target = side ?? tab.active
            guard tab.views.indices.contains(target) else { return }
            tab.insert(position ?? tab.views[target], at: edge, of: target)
        }
        UsageReporter.shared.used(.split)
    }

    func closePane(_ side: Int) { change { $0.remove(side) } }
    func movePane(_ side: Int, to edge: SplitEdge, of target: Int) { change { $0.move(side, to: edge, of: target) } }
    func swapPanes(_ side: Int, _ other: Int) { change { $0.swap(side, with: other) } }
    func arrange(_ arrangement: SplitArrangement) {
        let panesBefore = tab?.views.count ?? 0
        change { $0.arrange(arrangement) }
        if let tab, tab.views.count > panesBefore { UsageReporter.shared.used(.split) }
    }

    /// Closes every other pane, keeping this one's reading position.
    func keepPane(_ side: Int) {
        guard let tab, tab.isSplit, tab.views.indices.contains(side) else { return }
        change { tab in
            tab.views = [tab.views[side]]
            tab.arrangement = .pane
            tab.active = 0
        }
    }

    /// Takes a pane out of the split and gives it its own tab.
    func detachPane(_ side: Int, at index: Int? = nil) {
        guard let tab, tab.isSplit, tab.views.indices.contains(side),
              let current = tabs.firstIndex(where: { $0 === tab }) else { return }
        save()
        let position = tab.views[side]
        tab.remove(side)
        let detached = Tab(position.book)
        detached.views = [position]
        tabs.insert(detached, at: min(max(0, index ?? current + 1), tabs.count))
        // The tab was saved above. Its panes no longer match, so don't save it again.
        self.tab = nil
        select(detached)
    }

    /// ⌘D: split a single document, or go back to one.
    func toggleSplit() {
        guard let tab else { return }
        if tab.isSplit { keepPane(tab.active) } else { addPane() }
    }
}
