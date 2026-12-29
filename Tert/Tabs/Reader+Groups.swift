import AppKit

/// Switching, making and changing tab groups. `Reader+GroupMenu` shows them.
extension Reader {
    func setUpGroups() {
        NotificationCenter.default.addObserver(forName: TabGroups.didChange, object: nil, queue: nil) { [weak self] note in
            guard let self, note.object as? TabGroups === self.sharedGroups else { return }
            self.libraryControl.show(group: self.currentGroup.name)
            self.root.needsLayout = true
            self.refillMenu()
        }
    }

    func switchGroup(to destination: TabGroup) {
        guard groups.contains(where: { $0 === destination }) else { return }
        if destination === currentGroup {
            if tab == nil { select(destination.selection) }
            return
        }
        if let other = windows?.window(showing: destination), other.reader !== self {
            other.window.makeKeyAndOrderFront(nil)
            return
        }

        save()
        Motion.crossfade(root)
        currentGroup = destination
        tab = destination.selection
        searchBar.isHidden = true
        tabsView.position = 0
        render()
        loadGroup(destination)
    }

    /// Move the actual tabs, including every pane of a split. An empty group
    /// opens on the library, where the user can choose the first file.
    func createGroup(named name: String, withCurrentTabs: Bool) {
        let destination = TabGroup(name: name)
        if withCurrentTabs {
            destination.tabs = tabs
            destination.selected = currentGroup.selection
            currentGroup.tabs = []
            currentGroup.selected = nil
        }
        sharedGroups.add(destination)
        switchGroup(to: destination)
        UsageReporter.shared.used(.tabGroup)
    }

    func moveTab(_ item: Tab, to destination: TabGroup) {
        guard destination !== currentGroup,
              groups.contains(where: { $0 === destination }),
              tabs.contains(where: { $0 === item }) else { return }
        if item === tab { save() }
        destination.tabs.append(item)
        destination.selected = item
        close(item)
        windows?.window(showing: destination)?.reader.groupReceivedTabs()
    }

    /// Removing a group keeps its tabs open in the ordinary tab list.
    func removeCurrentGroup() {
        let removed = currentGroup
        guard removed !== ordinaryTabs else { return }
        ordinaryTabs.tabs.append(contentsOf: removed.tabs)
        if let selected = removed.selection { ordinaryTabs.selected = selected }
        switchGroup(to: ordinaryTabs)
        sharedGroups.remove(removed)
    }

    /// Tabs were added to the group on screen from elsewhere.
    func groupReceivedTabs() {
        if tab == nil { select(currentGroup.selection) } else { updateTabs() }
    }
}
