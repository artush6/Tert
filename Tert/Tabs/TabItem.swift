import AppKit

/// One tab in the strip: a title for each of its panes with thin lines between them, all on
/// one shape, and a close button that shows under the pointer.
final class TabItem {
    /// One for each pane, in the tab's order.
    let titles: [DragButton]
    let close: Button
    let isSelected: Bool
    /// Recognizes the same tab after the strip was built again.
    let id: UUID
    private(set) var frame = NSRect.zero
    /// The title of the pane being read, for scrolling it into view.
    private(set) var activeTitle: DragButton?
    private let hoverShape = Surface()
    private let lines: [Surface]
    private let textWidths: [CGFloat]
    private static let padding: CGFloat = 15

    init(reader: Reader, tab: Tab) {
        let isSelected = reader.tab === tab
        self.isSelected = isSelected
        id = tab.id
        titles = tab.views.indices.map { side in
            Self.title(reader: reader, tab: tab, side: side, isSelected: isSelected)
        }
        textWidths = titles.map { $0.attributedTitle.size().width }
        activeTitle = isSelected && titles.indices.contains(tab.active) ? titles[tab.active] : nil
        lines = titles.dropFirst().map { _ in Surface() }
        close = Button(nil, "Close " + tab.title) { [weak reader] in reader?.close(tab) }
        close.setIcon("xmark", size: 9, weight: .semibold)
        close.backing = isSelected ? .tabFill : .tabHover
        close.alphaValue = 0

        hoverShape.fill = .tabHover
        hoverShape.radius = HeaderLayout.controlHeight / 2
        hoverShape.alphaValue = 0
        lines.forEach { $0.fill = .outline }
        views.forEach { reader.tabLine.addSubview($0) }

        for title in titles {
            title.hovered = { [close, hoverShape] over in
                close.transition(to: over ? 1 : 0)
                // The selected tab already has its own shape.
                if !isSelected { hoverShape.transition(to: over ? 1 : 0) }
            }
        }
    }

    private static func title(reader: Reader, tab: Tab, side: Int, isSelected: Bool) -> DragButton {
        let book = tab.views[side].book
        let title = DragButton(nil, book.url.path)
        title.bounces = false
        title.style = .clear
        title.titleInset = padding - 2
        title.lineBreakMode = .byTruncatingMiddle
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingMiddle
        let isActive = isSelected && tab.active == side
        title.attributedTitle = NSAttributedString(string: book.title, attributes: [
            .font: NSFont.systemFont(ofSize: 13),
            .foregroundColor: isActive ? NSColor.ink : NSColor.secondaryLabelColor,
            .paragraphStyle: style
        ])
        title.setAccessibilityLabel(book.title)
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
        title.droppedAway = { @MainActor [weak reader] point in
            if let reader { reader.windows?.detach(tab, from: reader, at: point) }
        }
        title.context = { [weak reader] point in
            reader?.openMenu(at: point, width: 244) { [weak reader] in reader?.fillTabMenu($0, tab) }
        }
        return title
    }

    /// Lays the tab out from `start`. `share` is the width of every tab in the wide style.
    func place(at start: CGFloat, room: CGFloat, share: CGFloat?) {
        let widths = titleWidths(room: room, share: share)
        var x = start
        for (index, title) in titles.enumerated() {
            title.frame = NSRect(x: x, y: 0, width: widths[index], height: HeaderLayout.controlHeight)
            x = title.frame.maxX
            guard index < lines.count else { continue }
            lines[index].frame = NSRect(x: x, y: 9, width: 1, height: 14)
            x += 1
        }
        frame = NSRect(x: start, y: 0, width: x - start, height: HeaderLayout.controlHeight)
        hoverShape.frame = frame
        close.frame = NSRect(x: frame.maxX - 27, y: 5, width: 22, height: 22)
    }

    private var views: [NSView] { [hoverShape] + titles + lines + [close] }

    /// Slides over from where the tab was, when a neighbor opened or closed.
    func glide(from old: TabItem) { views.forEach { $0.glide(from: $0.frame.minX + old.frame.minX - frame.minX) } }

    func appear() { titles.forEach { $0.appear() } }

    /// Fades out where it was. The strip has forgotten it already.
    func leave() {
        titles.forEach { $0.isEnabled = false }
        for view in views { view.disappear { view.removeFromSuperview() } }
    }

    func remove() { views.forEach { $0.removeFromSuperview() } }

    private func titleWidths(room: CGFloat, share: CGFloat?) -> [CGFloat] {
        let count = CGFloat(titles.count)
        let shortest: CGFloat = 64
        if let share {
            // A split tab gets the room of one tab for all its titles, so leave space for its lines.
            let equal = ((share - (count - 1)) / count).rounded(.down)
            return titles.map { _ in max(shortest, equal) }
        }
        let longest: CGFloat = titles.count == 1 ? 240 : (titles.count == 2 ? 190 : 130)
        let wanted = textWidths.map { min(longest, max(shortest, $0.rounded(.up) + 2 * Self.padding + 2)) }
        let total = wanted.reduce(0, +)
        let available = room - (count - 1)
        guard total > available, available > 0 else { return wanted }
        // Shrink the titles together. Tabs with many panes stop at a readable width and scroll.
        return wanted.map { max(shortest, ($0 * available / total).rounded(.down)) }
    }
}
