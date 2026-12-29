import AppKit

/// The menu under the library button's arrow, and the field for a group's name.
extension Reader {
    func fillGroupMenu(_ panel: MenuPanel) {
        for group in groups {
            let isElsewhere = group !== currentGroup && windows?.window(showing: group) != nil && group !== ordinaryTabs
            let note = isElsewhere ? "Other window" : (group.count > 0 ? "\(group.count)" : nil)
            panel.addRow(group.title, note: note, isSelected: group === currentGroup) { [weak self] in
                self?.switchGroup(to: group)
            }
        }
        panel.addLine()
        panel.addRow("New Group", symbol: "plus", keepsOpen: true) { [weak self] in self?.askForName(.empty) }
        if !tabs.isEmpty, !currentGroup.loading {
            panel.addRow("Group These Tabs", symbol: "rectangle.stack", keepsOpen: true) { [weak self] in
                self?.askForName(.currentTabs)
            }
        }
        guard currentGroup !== ordinaryTabs, !currentGroup.loading else { return }
        panel.addRow("Rename", symbol: "pencil", keepsOpen: true) { [weak self] in self?.askForName(.rename) }
        panel.addRow("Ungroup", symbol: "rectangle.stack.badge.minus") { [weak self] in self?.removeCurrentGroup() }
    }

    /// The groups a tab can move to, as the second page of its menu.
    func fillGroupDestinations(_ panel: MenuPanel, for item: Tab) {
        panel.addTitle("Move to Group")
        for group in groups where group !== currentGroup {
            panel.addRow(group.title) { [weak self] in self?.moveTab(item, to: group) }
        }
        panel.addRow("New Group", symbol: "plus", keepsOpen: true) { [weak self] in self?.askForName(.moving(item)) }
    }

    enum GroupNaming {
        case empty, currentTabs, rename
        case moving(Tab)
    }

    func askForName(_ purpose: GroupNaming, value: String? = nil, problem: String? = nil) {
        var isRenaming = false
        if case .rename = purpose { isRenaming = true }
        let current = isRenaming ? currentGroup.name ?? "" : ""
        turnMenu { [weak self] panel in
            panel.addTitle(problem ?? (isRenaming ? "Rename Group" : "New Group"))
            panel.addField("Name", value: value ?? current) { self?.finishNaming(purpose, $0) }
            panel.addRow(isRenaming ? "Rename" : "Create", symbol: "return", keepsOpen: true) { [weak panel] in
                panel?.field?.submit()
            }
        }
    }

    private func finishNaming(_ purpose: GroupNaming, _ name: String) {
        guard !name.isEmpty else { return askForName(purpose, problem: "Type a name first") }
        var renamed: TabGroup?
        if case .rename = purpose { renamed = currentGroup }
        guard sharedGroups.isFree(name, except: renamed) else {
            return askForName(purpose, value: name, problem: "There is already a group with this name")
        }
        closeMenu()
        switch purpose {
        case .empty: createGroup(named: name, withCurrentTabs: false)
        case .currentTabs: createGroup(named: name, withCurrentTabs: true)
        case .rename: sharedGroups.rename(currentGroup, to: name)
        case .moving(let tab):
            let destination = TabGroup(name: name)
            sharedGroups.add(destination)
            moveTab(tab, to: destination)
            switchGroup(to: destination)
            UsageReporter.shared.used(.tabGroup)
        }
    }
}
