import AppKit

extension Reader {
    /// Keep the original tabs and selected keys at the top level for older sessions.
    func saveSession(to defaults: UserDefaults = .standard) {
        save()
        var session = ordinaryTabs.session
        session["groups"] = namedGroups.map(\.session)
        session["currentGroup"] = currentGroup.name
        defaults.set(session, forKey: "session")
    }

    /// Build the menu immediately. Inactive groups only need paths until first use.
    func restoreSession(from defaults: UserDefaults = .standard, reopen: Bool = Preferences.restoreTabs,
                        then done: @escaping () -> Void) {
        guard let session = defaults.dictionary(forKey: "session") else {
            done()
            return
        }
        let storedGroups = session["groups"] as? [[String: Any]] ?? []
        namedGroups = storedGroups.compactMap { record in
            guard let name = record["name"] as? String else { return nil }
            let group = TabGroup(name: name)
            group.pending = record
            return group
        }
        refreshGroupTitle()
        guard reopen else {
            done()
            return
        }
        var ordinary = session
        ordinary.removeValue(forKey: "groups")
        ordinaryTabs.pending = ordinary
        if let name = session["currentGroup"] as? String,
           let saved = namedGroups.first(where: { $0.name == name }) {
            currentGroup = saved
        }
        refreshGroupTitle()
        loadGroup(currentGroup, then: done)
    }

    func loadGroup(_ group: TabGroup, then done: @escaping () -> Void = {}) {
        guard let record = group.pending, !group.loading else {
            done()
            return
        }
        group.loading = true
        busy += 1
        spinner.startAnimation(nil)
        let openBooks = groups.flatMap(\.tabs).flatMap(\.views).map(\.book)
        Importer.queue.async {
            let restored = GroupSession.restore(record, reusing: openBooks)
            DispatchQueue.main.async {
                group.pending = nil
                group.loading = false
                self.busy -= 1
                if self.busy == 0 { self.spinner.stopAnimation(nil) }

                // A file may have opened or moved here while the disk reads were pending.
                group.tabs.insert(contentsOf: restored.tabs, at: 0)
                if group.selected == nil { group.selected = restored.selected }
                if group === self.currentGroup {
                    if self.tab == nil {
                        self.select(group.selection)
                    } else {
                        self.updateTabs()
                    }
                }
                done()
            }
        }
    }
}
