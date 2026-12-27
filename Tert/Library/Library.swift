import AppKit

/// The library: every document that was opened, by its cover. It shows below the header when no
/// tab is selected. `ReadingHistory` holds the list, `CoverLayout` decides where covers go.
final class Library: Surface {
    enum Section: Int, CaseIterable {
        case recent, pinned, folders
        var title: String { ["Recent", "Pinned", "Folders"][rawValue] }
    }

    var pick: (URL) -> Void = { _ in }
    /// Right-click on a document, with the pointer's position in the window.
    var showMenu: (URL, NSPoint) -> Void = { _, _ in }
    let openCard = OpenCard()
    let search = SearchField()
    private(set) var cards: [DocumentCard] = []
    private(set) var section = Section.recent
    private let history: ReadingHistory
    private let buttons = Section.allCases.map { Button(nil, $0.title) }
    private let scroll = NSScrollView()
    private let content = Surface()
    private let message = label("", 13, color: .secondaryLabelColor)
    private var headings: [NSTextField] = []
    private var groups: [CoverLayout.Group] = []
    private var showsOpenCard: Bool { section == .recent && search.text.isEmpty }

    init(history: ReadingHistory = .shared) {
        self.history = history
        super.init(frame: .zero)
        fill = .canvas
        for (button, section) in zip(buttons, Section.allCases) {
            button.invoke = { [weak self] in self?.show(section) }
            addSubview(button)
        }
        search.changed = { [weak self] _ in self?.reload(crossfading: true) }
        search.resized = { [weak self] in self?.placeSearch(animated: true) }
        message.alignment = .left
        scroll.automaticallyAdjustsContentInsets = false
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = content
        scroll.contentView.postsBoundsChangedNotifications = true
        [search, message, scroll].forEach { addSubview($0) }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(loadVisible), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        center.addObserver(self, selector: #selector(historyChanged), name: ReadingHistory.didChange, object: history)
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func historyChanged() { if !isHidden { reload(crossfading: true) } }

    func show(_ new: Section) {
        guard new != section else { return }
        section = new
        reload(crossfading: true)
        scroll.contentView.scroll(to: .zero)
    }

    // MARK: Filling

    /// Frees the covers while a document is open.
    func unload() {
        cards.forEach { $0.removeFromSuperview() }
        cards = []
        search.setOpen(false)
    }

    func reload(crossfading: Bool = false) {
        if crossfading { Motion.crossfade(scroll, duration: Motion.hover) }
        cards.forEach { $0.removeFromSuperview() }
        headings.forEach { $0.removeFromSuperview() }
        cards = []
        headings = []
        groups = []

        let pins = history.pins
        let existing = history.entries.filter { Importer.canOpen($0.url) && FileManager.default.fileExists(atPath: $0.path) }
        // A pin can be older than the list.
        let known = Set(existing.map(\.path))
        let otherPins = pins.filter { !known.contains($0) && FileManager.default.fileExists(atPath: $0) }
        let all = existing + otherPins.map { ReadingHistory.Entry(path: $0, aspect: nil) }
        let pinned = all.filter { pins.contains($0.path) }
        refreshButtons(counts: [all.count, pinned.count, nil])

        let term = search.text
        func matching(_ entries: [ReadingHistory.Entry]) -> [ReadingHistory.Entry] {
            term.isEmpty ? entries : entries.filter { $0.url.lastPathComponent.localizedStandardContains(term) }
        }
        switch section {
        case .recent: add(matching(all), pins: pins)
        case .pinned: add(matching(pinned), pins: pins)
        case .folders: addFolders(matching(all), pins: pins)
        }
        openCard.removeFromSuperview()
        if showsOpenCard {
            content.addSubview(openCard)
            groups[0].aspects.insert(ReadingHistory.usualAspect, at: 0)
        }
        if !cards.isEmpty || showsOpenCard { message.stringValue = "" }
        else if !term.isEmpty { message.stringValue = "No document is called “\(term)”" }
        else { message.stringValue = section == .pinned ? "Pin a document with the bookmark on its cover" : "Nothing here yet" }
        needsLayout = true
    }

    private func add(_ entries: [ReadingHistory.Entry], pins: [String], folder: String? = nil) {
        for entry in entries {
            // Below its folder's name, the kind says more than the folder again.
            let detail = folder == nil ? entry.url.deletingLastPathComponent().lastPathComponent : entry.url.pathExtension.uppercased()
            let card = DocumentCard(entry, isPinned: pins.contains(entry.path), detail: detail)
            card.open.invoke = { [weak self] in self?.pick(entry.url) }
            card.open.context = { [weak self] point in self?.showMenu(entry.url, point) }
            card.pin.invoke = { [weak self] in self?.history.togglePin(entry.path) }
            card.reshaped = { [weak self] in self?.reshape(entry.path, to: $0) }
            content.addSubview(card)
            cards.append(card)
        }
        if let folder {
            let heading = label(folder, 13, weight: .medium, color: .secondaryLabelColor)
            heading.alignment = .left
            content.addSubview(heading)
            headings.append(heading)
        }
        groups.append(.init(hasHeading: folder != nil, aspects: entries.map { $0.aspect ?? ReadingHistory.usualAspect }))
    }

    /// Folders in the order they were last used.
    private func addFolders(_ entries: [ReadingHistory.Entry], pins: [String]) {
        var order: [URL] = []
        var folders: [URL: [ReadingHistory.Entry]] = [:]
        for entry in entries {
            let folder = entry.url.deletingLastPathComponent()
            if folders[folder] == nil { order.append(folder) }
            folders[folder, default: []].append(entry)
        }
        for folder in order { add(folders[folder] ?? [], pins: pins, folder: folder.lastPathComponent) }
    }

    /// A picture arrived with another shape than the usual page.
    private func reshape(_ path: String, to aspect: CGFloat) {
        history.learn(aspect: aspect, of: path)
        guard var index = cards.firstIndex(where: { $0.entry.path == path }) else { return }
        if showsOpenCard { index += 1 }
        for group in groups.indices {
            if index < groups[group].aspects.count {
                groups[group].aspects[index] = aspect
                break
            }
            index -= groups[group].aspects.count
        }
        needsLayout = true
    }

    private func refreshButtons(counts: [Int?]) {
        for ((button, item), count) in zip(zip(buttons, Section.allCases), counts) {
            button.selected = item == section
            button.setAccessibilitySelected(item == section)
            let title = NSMutableAttributedString(string: item.title, attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: item == section ? NSColor.ink : .secondaryLabelColor])
            if let count, count > 0 {
                title.append(NSAttributedString(string: "  \(count)", attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular), .foregroundColor: NSColor.tertiaryLabelColor]))
            }
            button.attributedTitle = title
            button.toolTip = nil
        }
    }

    // MARK: Layout

    private var margin: CGFloat { max(28, min(72, bounds.width * 0.05)).rounded() }

    override func layout() {
        super.layout()
        guard bounds.width > 200, bounds.height > 120 else { return }
        let control = HeaderLayout.controlHeight
        let padding: CGFloat = 14
        // The first title lines up with the covers, not its shape.
        var start = margin - padding
        for button in buttons {
            let width = button.attributedTitle.size().width.rounded(.up) + 2 * padding
            button.frame = NSRect(x: start, y: 12, width: width, height: control)
            start = button.frame.maxX + 4
        }
        placeSearch(animated: false)
        message.frame = NSRect(x: margin, y: 76, width: bounds.width - 2 * margin, height: 18)
        let top: CGFloat = 60
        scroll.frame = NSRect(x: 0, y: top, width: bounds.width, height: max(1, bounds.height - top))
        placeCovers()
    }

    private func placeSearch(animated: Bool) {
        let height = HeaderLayout.controlHeight
        let width = search.isOpen ? SearchField.openWidth : 36
        let frame = NSRect(x: bounds.width - margin + 10 - width, y: 12, width: width, height: height)
        if animated { Motion.run(Motion.open) { search.animator().frame = frame } } else { search.frame = frame }
    }

    private func placeCovers() {
        let layout = CoverLayout(width: max(120, bounds.width - 2 * margin), coverHeight: bounds.width < 800 ? 172 : 208)
        let air: CGFloat = 12
        let result = layout.place(groups)
        let views: [NSView] = (showsOpenCard ? [openCard] : []) + cards
        for (view, cover) in zip(views, result.covers) {
            view.frame = NSRect(x: margin + cover.minX, y: air + cover.minY, width: cover.width,
                                height: cover.height + CoverLayout.titleHeight)
        }
        for (heading, frame) in zip(headings, result.headings) {
            heading.frame = NSRect(x: margin + frame.minX, y: air + frame.minY, width: frame.width, height: 18)
        }
        content.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: max(scroll.contentSize.height, air + result.height))
        loadVisible()
    }

    @objc private func loadVisible() {
        guard !isHidden else { return }
        let area = scroll.documentVisibleRect.insetBy(dx: 0, dy: -240)
        for card in cards where card.frame.intersects(area) { card.loadPicture() }
    }
}
