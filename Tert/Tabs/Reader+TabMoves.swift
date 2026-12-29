import AppKit

/// Moving whole tabs: along the strip, into a split, and between windows.
extension Reader {
    /// Nothing open and nothing waiting to be opened. Named groups outlive the window.
    var isEmpty: Bool { ordinaryTabs.isEmpty && currentGroup.isEmpty }

    /// Without this tab the window would be empty.
    func holdsOnly(_ tab: Tab) -> Bool {
        currentGroup === ordinaryTabs && ordinaryTabs.pending == nil && tabs.count == 1 && tabs[0] === tab
    }

    /// Looks through every window, because a tab can be dragged from one to another.
    func findTab(_ id: UUID) -> (owner: Reader, tab: Tab)? {
        for reader in windows?.all.map(\.reader) ?? [self] {
            if let tab = reader.tabs.first(where: { $0.id == id }) { return (reader, tab) }
        }
        return nil
    }

    /// Adds a tab that isn't in any window, and selects it.
    func insert(_ added: Tab, at index: Int? = nil) {
        tabs.insert(added, at: min(max(0, index ?? tabs.count), tabs.count))
        select(added)
    }

    func placeTab(_ id: UUID, _ placement: FilePlacement) {
        guard let (owner, dragged) = findTab(id) else { return }
        switch placement {
        case .newTab(let index):
            if owner === self { reorder(dragged, to: index ?? tabs.count) } else {
                owner.close(dragged)
                insert(dragged, at: index)
            }
        case .split(let edge, let side):
            split(with: dragged, from: owner, at: edge, of: side)
        case .replace(let side):
            swap(side, with: dragged, from: owner)
        }
        guard owner !== self else { return }
        root.window?.makeKeyAndOrderFront(nil)
        windows?.closeIfEmpty(owner)
    }

    /// `index` counts the tabs before the drop, including the dragged one.
    private func reorder(_ dragged: Tab, to index: Int) {
        guard let old = tabs.firstIndex(where: { $0 === dragged }) else { return }
        tabs.remove(at: old)
        tabs.insert(dragged, at: min(index > old ? index - 1 : index, tabs.count))
        updateTabs()
    }

    /// The dragged tab's panes join this one, keeping their own arrangement.
    private func split(with dragged: Tab, from owner: Reader, at edge: SplitEdge, of side: Int?) {
        guard let tab else { return }
        // Dropped on its own page: show a second view of it.
        if dragged === tab { return addPane(at: edge, of: side) }
        guard tab.views.count + dragged.views.count <= SplitArrangement.maximumPanes else { return }
        save()
        Motion.crossfade(split)
        owner.close(dragged)
        tab.insert(dragged, at: edge, of: side ?? tab.active)
        render()
        UsageReporter.shared.used(.split)
    }

    /// The pane shows the dragged document, and the dragged tab keeps the pane's old one.
    /// Nothing closes this way.
    private func swap(_ side: Int, with dragged: Tab, from owner: Reader) {
        guard let tab, tab !== dragged, !dragged.isSplit, tab.views.indices.contains(side) else { return }
        save()
        if owner.tab === dragged { owner.save() }
        let shown = tab.views[side]
        tab.views[side] = dragged.views[0]
        dragged.views[0] = shown
        tab.active = side
        render()
        if owner !== self { owner.render() }
    }
}
