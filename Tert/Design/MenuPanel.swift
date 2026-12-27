import AppKit

/// Tert's menu. It opens under a button or at the pointer, stays inside the window and can hold
/// grids of pictures and a text field, which a system menu can't. `Reader+Menus` opens and
/// closes it. Only the menu bar still uses system menus.
final class MenuPanel: Panel {
    /// Closes the panel. Commands call it before they run.
    var dismiss: () -> Void = {}
    /// Holds the rows. Scrolls when a long list doesn't fit the window.
    let items = Surface()
    private(set) var field: MenuField?
    private let scroll = NSScrollView()
    private let width: CGFloat
    private let padding = Shape.panelPadding
    private var end = Shape.panelPadding
    /// False while the panel fades out.
    var takesClicks = true

    init(width: CGFloat) {
        self.width = width
        super.init(frame: .zero)
        fill = .floating
        isRaised = true
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.verticalScrollElasticity = .none
        scroll.automaticallyAdjustsContentInsets = false
        scroll.documentView = items
        content.addSubview(scroll)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// The size that shows everything added so far.
    var contentSize: NSSize { NSSize(width: width, height: end + padding) }
    var isEditing: Bool { field?.input.currentEditor() != nil }

    override func hitTest(_ point: NSPoint) -> NSView? { takesClicks ? super.hitTest(point) : nil }
    // Without this a click between the items would reach the page behind.
    override func mouseDown(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}

    override func layout() {
        super.layout()
        scroll.frame = content.bounds
        items.frame = NSRect(origin: .zero, size: contentSize)
    }

    // MARK: Filling

    func removeAll() {
        items.subviews.forEach { $0.removeFromSuperview() }
        field = nil
        end = padding
    }

    func addTitle(_ text: String) {
        let title = label(text, 12, color: .secondaryLabelColor)
        title.alignment = .left
        add(title, height: 28, inset: padding + 12, top: 6)
    }

    func addLine() {
        // Nothing to separate from at the top.
        guard !items.subviews.isEmpty else { return }
        let line = Surface()
        line.fill = .divider
        end += 7
        add(line, height: 1, inset: padding + 12)
        end += 7
    }

    /// `keepsOpen` is for a choice that the panel itself shows, such as its next page.
    func addRow(_ title: String, symbol: String? = nil, note: String? = nil, isSelected: Bool = false,
                isEnabled: Bool = true, keepsOpen: Bool = false, action: @escaping () -> Void) {
        let row = MenuRow(title, symbol: symbol, note: note, isSelected: isSelected) { [weak self] in
            if !keepsOpen { self?.dismiss() }
            action()
        }
        row.isEnabled = isEnabled
        row.alphaValue = isEnabled ? 1 : 0.35
        if isSelected || items.subviews.last is MenuRow { end += 2 }
        add(row, height: MenuRow.height, inset: padding)
    }

    func addField(_ placeholder: String, value: String = "", commit: @escaping (String) -> Void) {
        let new = MenuField(placeholder, value: value, commit)
        add(new, height: MenuRow.height, inset: padding)
        end += 4
        field = new
    }

    func addGrid(_ tiles: [MenuTile], columns: Int, tileHeight: CGFloat) {
        let gap: CGFloat = 4
        let inset = padding
        let tileWidth = ((width - 2 * inset - gap * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
        for (index, tile) in tiles.enumerated() {
            let column = CGFloat(index % columns), row = CGFloat(index / columns)
            tile.frame = NSRect(x: inset + column * (tileWidth + gap), y: end + row * (tileHeight + gap),
                                width: tileWidth, height: tileHeight)
            items.addSubview(tile)
        }
        let rows = CGFloat((tiles.count + columns - 1) / columns)
        end += rows * (tileHeight + gap) - gap
    }

    private func add(_ view: NSView, height: CGFloat, inset: CGFloat, top: CGFloat = 0) {
        view.frame = NSRect(x: inset, y: end + top, width: width - 2 * inset, height: height - top)
        items.addSubview(view)
        end += height
    }

    // MARK: Arrow keys

    private var choices: [Button] { items.subviews.compactMap { $0 as? Button }.filter(\.isEnabled) }

    func moveHighlight(by step: Int) {
        let choices = choices
        guard !choices.isEmpty else { return }
        let old = choices.firstIndex(where: \.over)
        let new = old.map { ($0 + step + choices.count) % choices.count } ?? (step > 0 ? 0 : choices.count - 1)
        old.map { choices[$0].setOver(false) }
        choices[new].setOver(true)
        choices[new].scrollToVisible(choices[new].bounds)
    }

    func chooseHighlighted() { choices.first(where: \.over)?.invoke() }
}
