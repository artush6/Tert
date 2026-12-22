import AppKit

/// One clickable title. A split tab has two titles and a thin divider between them.
struct TabItem {
    let title: Button
    let close: Button
    let picker: Button?
    let separator: Surface?
    let selected: Bool
    let active: Bool
    private let titleWidth: CGFloat

    init(reader: Reader, tab: Tab, side: Int) {
        let book = tab.views[side].book
        let split = tab.views.count == 2
        let selected = reader.tab === tab
        self.selected = selected
        active = selected && tab.active == side

        let title = Button(nil, book.url.path)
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
        title.context = { [weak reader] in reader?.tabMenu(tab) ?? NSMenu() }
        close = Button(nil, split ? "Close This Side" : "Close " + book.name) { [weak reader] in
            guard let reader else { return }
            if split {
                if reader.tab !== tab { reader.select(tab) }
                reader.merge(keeping: 1 - side)
            } else {
                reader.close(tab)
            }
        }
        close.setIcon("xmark", size: 8.5, weight: .bold)
        if split {
            picker = Button(nil, "Choose Document for This Side") { [weak reader] in
                guard let reader else { return }
                if reader.tab !== tab { reader.select(tab) }
                reader.activate(side)
                reader.paneMenu(side)
            }
            picker?.setIcon("chevron.down", size: 8.5, weight: .bold)
        } else {
            picker = nil
        }
        separator = split && side == 0 ? Surface() : nil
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
        let split = picker != nil
        let dividerWidth: CGFloat = 1
        let halfRoom = ((room - dividerWidth) / 2).rounded(.down)
        // Keep both close buttons reachable at the minimum window width.
        let minimumSide: CGFloat = 104
        if let equalShare {
            if split {
                let halfShare = ((equalShare - dividerWidth) / 2).rounded(.down)
                return max(minimumSide, halfShare)
            }
            return max(150, equalShare)
        }

        let spaceForControls: CGFloat = 68
        let preferredWidth = (titleWidth + spaceForControls).rounded()
        if split {
            let limit = min(220, halfRoom)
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
