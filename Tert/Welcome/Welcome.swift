import AppKit
import PDFKit

/// The start screen: open a file, try the sample, or reopen a recent document.
/// Recent files come from macOS's per-app history; pins are stored by Tert.
final class Welcome: Surface {
    let back = Button("chevron.left", "Return to Open Tabs  Esc")
    let groupButton = Button(nil, "Tab Groups")
    let open = Button(nil, "Open Documents")
    let tour = Button(nil, "Open First Pages")
    let mark = Mark()
    let title = label("Tert", 32, weight: .semibold, color: .ink)
    let heading = label("Recent Files", 20, weight: .semibold, color: .ink)
    let toggle = ViewToggle()
    let sort = Button("arrow.up.arrow.down", "Sort Recent Files")
    let scroll = NSScrollView()
    let content = Surface()
    let empty = DropZone()
    var pick: (URL) -> Void = { _ in }
    var compare: (URL) -> Void = { _ in }
    /// Left edge of the window's title bar controls, so the back button sits beside them.
    var leading: CGFloat = 84 { didSet { if leading != oldValue { needsLayout = true } } }
    private var entries = [RecentFile]()
    private var pins: [String] {
        get { UserDefaults.standard.stringArray(forKey: "pinnedFiles") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "pinnedFiles") }
    }
    private var asList = UserDefaults.standard.bool(forKey: "listView")
    private var byName = UserDefaults.standard.bool(forKey: "sortByName")

    override init(frame: NSRect) {
        super.init(frame: frame)
        fill = .paper
        title.alignment = .left
        heading.alignment = .left
        open.style = .primary
        open.setTitle("Open File…", size: 13, weight: .medium, color: .paper)
        tour.setTitle("Try a sample", size: 12.5, weight: .regular, color: .secondaryLabelColor)
        tour.cornerRadius = 15
        back.setIcon("chevron.left", size: 13, weight: .semibold)
        back.isHidden = true
        groupButton.titleInset = 10
        sort.setIcon("arrow.up.arrow.down", size: 12, weight: .medium)
        toggle.set(asList, animated: false)
        toggle.change = { [weak self] in self?.setList($0) }
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 24, right: 0)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = content
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(loadVisible),
            name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        [back, groupButton, mark, title, heading, toggle, sort, open, tour, scroll, empty].forEach { addSubview($0) }
        sort.invoke = { [weak self] in self?.showSort() }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setList(_ list: Bool) {
        asList = list
        UserDefaults.standard.set(list, forKey: "listView")
        Motion.run(Motion.standard) {
            self.animatesCards = true
            self.layoutCards()
            self.animatesCards = false
        }
    }
    private var animatesCards = false
    private func showSort() {
        let menu = NSMenu()
        for (title, name) in [("Last Opened", false), ("Name", true)] {
            menu.option(title, checked: name == byName, symbol: name ? "textformat" : "clock") { [weak self] in
                self?.byName = name
                UserDefaults.standard.set(name, forKey: "sortByName")
                self?.reload()
                self?.cascade()
            }
        }
        menu.show(sort)
    }
    private func togglePin(_ url: URL) {
        if pins.contains(url.path) { pins.removeAll { $0 == url.path } }
        else { pins.insert(url.path, at: 0) }
        reload()
        cascade()
    }
    private func fileMenu(_ url: URL) -> NSMenu {
        let menu = NSMenu()
        menu.option("Open", symbol: "doc") { [weak self] in self?.pick(url) }
        if !back.isHidden { menu.option("Open Beside Current Tab", symbol: "rectangle.split.2x1") { [weak self] in self?.compare(url) } }
        let pinned = pins.contains(url.path)
        menu.option(pinned ? "Unpin" : "Pin to Top", symbol: pinned ? "pin.slash" : "pin") { [weak self] in self?.togglePin(url) }
        menu.addItem(.separator())
        menu.option("Show in Finder", symbol: "folder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        return menu
    }

    func unload() {
        entries.forEach { $0.removeFromSuperview() }
        entries.removeAll()
    }
    func reload() {
        let urls = NSDocumentController.shared.recentDocumentURLs.filter {
            Importer.extensions.contains($0.pathExtension.lowercased()) && !$0.path.hasPrefix(Bundle.main.bundlePath)
        }
        display(urls)
    }
    func display(_ urls: [URL]) {
        unload()
        let pinned = pins
        var recent = urls.filter { !pinned.contains($0.path) }
        if byName { recent.sort { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending } }
        for url in pinned.map({ URL(fileURLWithPath: $0) }) + recent {
            let item = RecentFile(url: url, pinned: pinned.contains(url.path))
            item.open.invoke = { [weak self] in self?.pick(url) }
            item.open.context = { [weak self] in self?.fileMenu(url) ?? NSMenu() }
            item.pin.invoke = { [weak self] in self?.togglePin(url) }
            content.addSubview(item)
            entries.append(item)
        }
        needsLayout = true
        scroll.contentView.scroll(to: .zero)
    }
    /// Fades the cards in one after another, top-left first.
    func cascade() {
        layoutSubtreeIfNeeded()
        for (i, item) in entries.enumerated() where i < 18 {
            item.appear(scale: 0.96, delay: Double(i) * 0.025, duration: Motion.standard)
        }
    }

    @objc private func loadVisible() {
        let area = scroll.documentVisibleRect.insetBy(dx: 0, dy: -120)
        for item in entries where item.frame.intersects(area) { item.loadThumbnail() }
    }

    private var column: (inset: CGFloat, width: CGFloat) {
        let inset = max(40, ((bounds.width - min(1080, bounds.width * 0.88)) / 2).rounded())
        return (inset, bounds.width - inset * 2)
    }

    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        guard w > 300, h > 200 else { return }
        let (inset, width) = column
        let right = inset + width
        back.frame = NSRect(x: leading, y: 12, width: 30, height: 28)
        let groupStart = back.isHidden ? leading : back.frame.maxX + 4
        let contentWidth = groupButton.intrinsicContentSize.width
        let groupWidth = min(240, contentWidth + 2 * groupButton.titleInset)
        groupButton.frame = NSRect(x: groupStart, y: 12, width: groupWidth, height: 28)
        mark.frame = NSRect(x: inset - 2, y: 66, width: 36, height: 36)
        title.frame = NSRect(x: inset + 42, y: 62, width: 120, height: 44)
        open.frame = NSRect(x: right - 120, y: 66, width: 120, height: 34)
        tour.frame = NSRect(x: right - 232, y: 68, width: 104, height: 30)
        heading.frame = NSRect(x: inset - 1, y: 142, width: 240, height: 28)
        toggle.frame = NSRect(x: right - 104, y: 140, width: 66, height: 30)
        sort.frame = NSRect(x: right - 30, y: 140, width: 30, height: 30)
        let hasEntries = !entries.isEmpty
        [heading, toggle, sort, scroll].forEach { $0.isHidden = !hasEntries }
        empty.isHidden = hasEntries
        let zone = NSSize(width: min(460, width), height: 230)
        empty.frame = NSRect(x: ((w - zone.width) / 2).rounded(), y: max(150, ((h - zone.height) / 2 + 30).rounded()),
                             width: zone.width, height: zone.height)
        scroll.frame = NSRect(x: inset - 8, y: 186, width: width + 16, height: max(1, h - 186))
        layoutCards()
    }

    private func layoutCards() {
        let width = scroll.frame.width - 16
        let columns = asList ? 1 : max(2, Int((width + 24) / 196))
        let gutter: CGFloat = asList ? 0 : 24
        let cellWidth = floor((width - gutter * CGFloat(columns - 1)) / CGFloat(columns))
        let cellHeight = asList ? CGFloat(56) : min(228, cellWidth * 1.08) + 50
        let step = cellHeight + (asList ? 4 : 22)
        let rows = (entries.count + columns - 1) / columns
        content.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(scroll.contentSize.height, step * CGFloat(rows) + 8))
        for (i, item) in entries.enumerated() {
            item.list = asList
            let frame = NSRect(x: 8 + CGFloat(i % columns) * (cellWidth + gutter), y: 4 + CGFloat(i / columns) * step,
                               width: cellWidth, height: cellHeight)
            if animatesCards { item.animator().frame = frame } else { item.frame = frame }
        }
        loadVisible()
    }
}
