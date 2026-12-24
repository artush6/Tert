import AppKit

/// One clickable title. A split tab has a title for each pane, with thin dividers between them.
struct TabItem {
    let title: DragButton
    let close: Button
    let picker: Button?
    let separator: Surface?
    let selected: Bool
    let active: Bool
    private let titleWidth: CGFloat
    /// How many panes the tab has.
    private let sides: Int

    init(reader: Reader, tab: Tab, side: Int) {
        let book = tab.views[side].book
        let split = tab.isSplit
        sides = tab.views.count
        let selected = reader.tab === tab
        self.selected = selected
        active = selected && tab.active == side

        let title = DragButton(nil, book.url.path)
        self.title = title
        title.bounces = false
        title.cornerRadius = 14
        title.titleInset = 28
        title.lineBreakMode = .byTruncatingMiddle
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingMiddle
        title.attributedTitle = NSAttributedString(string: book.name, attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: active ? .medium : .regular),
            .foregroundColor: active ? NSColor.ink : NSColor.secondaryLabelColor,
            .paragraphStyle: style
        ])
        titleWidth = title.attributedTitle.size().width
        title.invoke = { [weak reader] in
            if reader?.tab === tab {
                reader?.activate(side)
            } else {
                tab.active = side
                reader?.select(tab)
            }
        }
        title.cargo = { .init(type: DropPayload.tabType, value: tab.id.uuidString, image: TabPreview.title(tab.name),
                              imageAway: { TabPreview.window(tab) }) }
        title.droppedAway = { [weak reader] point in
            if let reader { reader.windows?.detach(tab, from: reader, at: point) }
        }
        title.context = { [weak reader] in reader?.tabMenu(tab) ?? NSMenu() }
        close = Button(nil, split ? "Close This Pane" : "Close " + book.name) { [weak reader] in
            guard let reader else { return }
            if split {
                if reader.tab !== tab { reader.select(tab) }
                reader.closePane(side)
            } else {
                reader.close(tab)
            }
        }
        close.setIcon("xmark", size: 8.5, weight: .bold)
        if split {
            picker = Button(nil, "Document, Move and Close") { [weak reader] in
                guard let reader else { return }
                if reader.tab !== tab { reader.select(tab) }
                reader.activate(side)
                reader.showPaneMenu(side)
            }
            picker?.setIcon("chevron.down", size: 8.5, weight: .bold)
        } else {
            picker = nil
        }
        separator = side < tab.views.count - 1 ? Surface() : nil
        separator?.fill = .separatorColor
        if let separator { reader.tabLine.addSubview(separator) }
        reader.tabLine.addSubview(title)
        let accessories = [close, picker].compactMap { $0 }
        for button in accessories {
            button.contentTintColor = .secondaryLabelColor
            button.alphaValue = selected ? 1 : 0
            reader.tabLine.addSubview(button)
        }
        title.hovered = { over in
            for button in accessories { button.transition(to: over || selected ? 1 : 0, duration: 0.12) }
        }
    }

    func width(room: CGFloat, equalShare: CGFloat?) -> CGFloat {
        let split = sides > 1
        let dividers = CGFloat(sides - 1)
        /// One pane's part of a width shared by the whole tab.
        func part(of width: CGFloat) -> CGFloat { ((width - dividers) / CGFloat(sides)).rounded(.down) }
        // Keep both close buttons of a two-way split reachable at the minimum window width.
        // Tabs with more panes scroll.
        let minimumSide: CGFloat = 104
        if let equalShare {
            if split {
                return max(minimumSide, part(of: equalShare))
            }
            return max(150, equalShare)
        }

        let spaceForControls: CGFloat = 68
        let preferredWidth = (titleWidth + spaceForControls).rounded()
        if split {
            let limit = min(220, part(of: room))
            let readable = max(124, preferredWidth)
            let fitted = min(limit, readable)
            return max(minimumSide, fitted)
        }
        let available = max(150, room)
        let limit = min(260, available)
        let readable = max(140, preferredWidth)
        return min(limit, readable)
    }

    func place(in frame: NSRect) {
        title.frame = frame
        close.frame = NSRect(x: frame.minX + 8, y: 6, width: 16, height: 16)
        picker?.frame = NSRect(x: frame.maxX - 24, y: 6, width: 16, height: 16)
        separator?.frame = NSRect(x: frame.maxX, y: 8, width: 1, height: 12)
    }
}
