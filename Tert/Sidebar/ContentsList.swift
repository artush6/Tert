import AppKit

/// The table of contents in the side bar. A table view, so long books only build visible rows.
final class ContentsList: NSView, NSTableViewDataSource, NSTableViewDelegate {
    override var isFlipped: Bool { true }

    var entries: [ContentsEntry] = [] {
        didSet {
            guard entries != oldValue else { return }
            current = nil
            table.reloadData()
        }
    }
    var choose: (ContentsEntry) -> Void = { _ in }
    private(set) var current: Int?
    private let scroll = NSScrollView()
    private let table = NSTableView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        table.addTableColumn(NSTableColumn(identifier: .init("title")))
        table.headerView = nil
        table.style = .plain
        table.backgroundColor = .clear
        table.selectionHighlightStyle = .none
        table.intercellSpacing = .zero
        table.rowHeight = 34
        table.focusRingType = .none
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityLabel("Contents")
        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 14, right: 0)
        addSubview(scroll)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        scroll.frame = bounds
        table.tableColumns.first?.width = scroll.contentSize.width
    }

    /// Marks the entry being read and brings it into view.
    func follow(held: ContentsEntry?, page: Int, height: CGFloat) {
        mark(DocumentContents.current(in: entries, held: held, page: page, height: height))
    }

    private func mark(_ index: Int?) {
        guard index != current else { return }
        let old = current
        current = index
        for row in [old, index].compactMap({ $0 }) { rowView(row)?.mark(isCurrent: row == index) }
        revealCurrent()
    }

    func revealCurrent() {
        guard let current, !isHidden, bounds.height > 0 else { return }
        table.scrollRowToVisible(current)
    }

    private func rowView(_ index: Int) -> ContentsRow? {
        guard index < table.numberOfRows else { return nil }
        return table.view(atColumn: 0, row: index, makeIfNecessary: false) as? ContentsRow
    }

    func numberOfRows(in tableView: NSTableView) -> Int { entries.count }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let identifier = NSUserInterfaceItemIdentifier("entry")
        let view = tableView.makeView(withIdentifier: identifier, owner: nil) as? ContentsRow ?? ContentsRow()
        view.identifier = identifier
        view.show(entries[row], isCurrent: row == current)
        view.choose = { [weak self] in
            guard let self, self.entries.indices.contains(row) else { return }
            self.mark(row)
            self.choose(self.entries[row])
        }
        return view
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { false }
}
