import AppKit
import PDFKit

extension Reader {
    func save() {
        guard let tab else { return }
        for index in tab.views.indices {
            let book = tab.views[index].book
            tab.views[index] = panes[index].snapshot(book)
        }
    }

    func select(_ newTab: Tab?) {
        if newTab !== tab {
            save()
            closeMenu()
            // Between two documents only the pages change. The library replaces everything.
            if newTab == nil || tab == nil { Motion.crossfade(root) } else { Motion.crossfade(split, duration: Motion.hover) }
        }
        if let newTab { currentGroup.selected = newTab }
        tab = newTab
        render()
    }

    func render() {
        updating = true
        let count = tab?.views.count ?? 0
        preparePanes(count)
        for unused in panes.dropFirst(count) { unused.view.document = nil }
        split.show(Array(panes.prefix(max(1, count))), arrangement: tab?.arrangement ?? .pane)
        updateTabs()
        sync()
        if let tab {
            for (index, position) in tab.views.enumerated() {
                let pane = panes[index]
                pane.layoutSubtreeIfNeeded()
                pane.view.clearSelection()
                pane.display(position)
            }
            root.window?.makeFirstResponder(pdf)
        }
        updating = false
        attachSidebar()
        refresh()
        refillMenu()
    }

    func close(_ item: Tab) {
        guard let index = tabs.firstIndex(where: { $0 === item }) else { return }
        tabs.remove(at: index)
        if tab !== item {
            updateTabs()
        } else if tabs.isEmpty {
            select(nil)
        } else {
            let nextIndex = min(index, tabs.count - 1)
            select(tabs[nextIndex])
        }
    }

    func cycle(_ step: Int) {
        guard let index = tabs.firstIndex(where: { $0 === tab }), tabs.count > 1 else { return }
        select(tabs[(index+step+tabs.count) % tabs.count])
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
        Motion.crossfade(pane)
        pane.display(state)
        refresh()
        refillMenu()
    }
}
