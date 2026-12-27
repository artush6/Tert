import AppKit

extension Reader {
    /// Keep the original tabs and selected keys at the top level for older sessions.
    func sessionRecord() -> [String: Any] {
        save()
        var session = ordinaryTabs.session
        session["groups"] = sharedGroups.all.map(\.session)
        session["currentGroup"] = currentGroup.name
        return session
    }

    /// Build the menu immediately. Inactive groups only need paths until first use.
    func restoreSession(_ session: [String: Any], reopen: Bool, then done: @escaping () -> Void) {
        let saved = sharedGroups.add(savedIn: session)
        guard reopen else {
            done()
            return
        }
        var ordinary = session
        ordinary.removeValue(forKey: "groups")
        ordinary.removeValue(forKey: "windows")
        ordinaryTabs.pending = ordinary
        if let name = session["currentGroup"] as? String,
           let group = saved[name] ?? sharedGroups.all.first(where: { $0.name == name }),
           windows?.window(showing: group) == nil {
            currentGroup = group
        }
        libraryControl.show(group: currentGroup.name)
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
                // By now another window may show it.
                let reader = group === self.currentGroup ? self : self.windows?.window(showing: group)?.reader
                reader?.groupReceivedTabs()
                done()
            }
        }
    }
}
