import AppKit

/// Opening and leaving the library, and the menu of a document in it.
extension Reader {
    func setUpLibrary() {
        library.pick = { [weak self] in self?.open([$0]) }
        library.openCard.button.invoke = { [weak self] in self?.choose() }
        library.showMenu = { [weak self] url, point in
            self?.openMenu(at: point, width: 230) { [weak self] in self?.fillDocumentMenu($0, url) }
        }
        library.reload()
    }

    func showLibrary() {
        UsageReporter.shared.used(.library)
        select(nil)
    }

    /// Back to the tab that was open before.
    func leaveLibrary() {
        guard tab == nil, let last = currentGroup.selection else { return }
        select(last)
    }

    private func fillDocumentMenu(_ panel: MenuPanel, _ url: URL) {
        let history = ReadingHistory.shared
        panel.addRow("Open", symbol: "doc") { [weak self] in self?.open([url]) }
        if let last = currentGroup.selection, last.canSplit {
            panel.addRow("Open Beside Last Tab", symbol: "rectangle.split.2x1") { [weak self] in
                self?.select(last)
                self?.open([url], placement: .split(.right))
            }
        }
        let isPinned = history.pins.contains(url.path)
        panel.addRow(isPinned ? "Unpin" : "Pin", symbol: isPinned ? "bookmark.slash" : "bookmark") { history.togglePin(url.path) }
        panel.addRow("Show in Finder", symbol: "folder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        panel.addLine()
        panel.addRow("Remove from Library", symbol: "minus.circle") { history.remove(url.path) }
    }
}
