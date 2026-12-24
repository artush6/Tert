import AppKit

extension Reader {
    func switchGroup(to destination: TabGroup) {
        guard groups.contains(where: { $0 === destination }) else { return }
        if destination === currentGroup {
            if tab == nil { select(destination.selection) }
            return
        }

        save()
        currentGroup = destination
        tab = destination.selection
        searchBar.isHidden = true
        tabsView.position = 0
        render()
        loadGroup(destination)
    }

    /// Move the actual tabs, including every pane of a split. An empty group
    /// opens on the welcome screen where the user can choose the first file.
    func createGroup(named name: String, withCurrentTabs: Bool) {
        let destination = TabGroup(name: name)
        if withCurrentTabs {
            destination.tabs = tabs
            destination.selected = currentGroup.selection
            currentGroup.tabs = []
            currentGroup.selected = nil
        }
        namedGroups.append(destination)
        switchGroup(to: destination)
    }

    func moveTab(_ item: Tab, to destination: TabGroup) {
        guard destination !== currentGroup,
              groups.contains(where: { $0 === destination }),
              tabs.contains(where: { $0 === item }) else { return }
        destination.tabs.append(item)
        destination.selected = item
        close(item)
        refreshGroupTitle()
    }

    /// Removing a group keeps its tabs open in the ordinary tab list.
    func removeCurrentGroup() {
        let removed = currentGroup
        guard removed !== ordinaryTabs else { return }
        ordinaryTabs.tabs.append(contentsOf: removed.tabs)
        if let selected = removed.selection { ordinaryTabs.selected = selected }
        switchGroup(to: ordinaryTabs)
        namedGroups.removeAll { $0 === removed }
        refreshGroupTitle()
    }

    /// Takes over groups from another window. Names stay unique, because the session finds
    /// the current group by name.
    func adopt(_ groups: [TabGroup]) {
        for group in groups {
            let name = group.name ?? ""
            var unique = name
            var number = 2
            while namedGroups.contains(where: { $0.title.localizedCaseInsensitiveCompare(unique) == .orderedSame }) {
                unique = "\(name) \(number)"
                number += 1
            }
            group.name = unique
            namedGroups.append(group)
        }
        refreshGroupTitle()
    }

    func setUpGroups() {
        groupButton.setIcon("chevron.down", size: 11, weight: .medium)
        welcome.groupButton.setIcon("chevron.down", size: 10, weight: .medium)
        welcome.groupButton.imagePosition = .imageTrailing
        welcome.groupButton.lineBreakMode = .byTruncatingTail
        for button in [groupButton, welcome.groupButton] {
            button.invoke = { [weak self, weak button] in
                guard let self, let button else { return }
                self.groupMenu().show(button)
            }
        }
    }

    func refreshGroupTitle() {
        let title = currentGroup.name ?? "Tab Groups"
        welcome.groupButton.setTitle(title, size: 12)
        welcome.needsLayout = true
        groupButton.selected = currentGroup !== ordinaryTabs
        for button in [groupButton, welcome.groupButton] {
            button.toolTip = "Tab Groups · \(currentGroup.title)"
            button.setAccessibilityLabel("Tab Groups, \(currentGroup.title)")
        }
    }

    func groupMenu() -> NSMenu {
        let menu = NSMenu()
        for group in groups {
            menu.option(group.title, checked: group === currentGroup) { [weak self] in
                self?.switchGroup(to: group)
            }
        }
        menu.addItem(.separator())
        menu.option("New Empty Tab Group…") { [weak self] in
            self?.promptForGroup()
        }
        if !tabs.isEmpty, !currentGroup.loading {
            menu.option("New Tab Group with \(currentGroup.tabCount)…") { [weak self] in
                self?.promptForGroup(withCurrentTabs: true)
            }
        }
        if currentGroup !== ordinaryTabs, !currentGroup.loading {
            menu.addItem(.separator())
            menu.option("Rename Tab Group…") { [weak self] in self?.promptForGroup(renaming: true) }
            menu.option("Ungroup Tabs") { [weak self] in self?.removeCurrentGroup() }
        }
        return menu
    }

    func addGroupDestinations(to menu: NSMenu, for item: Tab) {
        let destinations = NSMenu()
        for group in groups where group !== currentGroup {
            destinations.option(group.name ?? "Ungrouped Tabs") { [weak self] in
                self?.moveTab(item, to: group)
            }
        }
        destinations.option("New Tab Group…") { [weak self] in self?.promptForGroup(moving: item) }
        menu.addItem(withTitle: "Move to Tab Group", action: nil, keyEquivalent: "").submenu = destinations
    }

    private func promptForGroup(renaming: Bool = false, withCurrentTabs: Bool = false, moving: Tab? = nil) {
        let alert = NSAlert()
        alert.messageText = renaming ? "Rename Tab Group" : "New Tab Group"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "Group name"
        if renaming { field.stringValue = currentGroup.title }
        alert.accessoryView = field
        alert.addButton(withTitle: renaming ? "Rename" : "Create")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        while alert.runModal() == .alertFirstButtonReturn {
            let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let duplicate = namedGroups.contains { group in
                if renaming && group === currentGroup { return false }
                return group.title.localizedCaseInsensitiveCompare(name) == .orderedSame
            }
            guard !name.isEmpty, !duplicate else {
                alert.informativeText = "Choose a unique, nonempty name."
                continue
            }
            if renaming {
                currentGroup.name = name
                refreshGroupTitle()
            } else if let moving {
                let destination = TabGroup(name: name)
                namedGroups.append(destination)
                moveTab(moving, to: destination)
                switchGroup(to: destination)
            } else {
                createGroup(named: name, withCurrentTabs: withCurrentTabs)
            }
            return
        }
    }
}
