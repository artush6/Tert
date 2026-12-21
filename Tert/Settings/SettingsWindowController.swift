import AppKit

/// The Settings window (⌘,): General, Tab Bar and Reading. Every control writes to
/// `Preferences`, which tells the reader to apply the change right away.
final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()
    private let appearance = Segments(AppearanceChoice.allCases.map(\.title))
    private let restore = NSSwitch()
    private let cards = TabBarStyle.allCases.map(TabStyleCard.init)
    private let layoutPicker = NSPopUpButton()
    private let pageSpacing = Segments(Preferences.pageGaps.map(\.0))
    private let thumbSpacing = Segments(Preferences.previewGaps.map(\.0))

    private init() {
        let width: CGFloat = 500
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 100),
                              styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Settings"
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        super.init(window: window)

        let root = Surface()
        root.fill = .paper
        var y: CGFloat = 48
        let inset: CGFloat = 28, inner = width - inset * 2
        func section(_ title: String) {
            let heading = label(title, 12, weight: .semibold, color: .secondaryLabelColor)
            heading.alignment = .left
            heading.frame = NSRect(x: inset + 4, y: y, width: inner, height: 16)
            root.addSubview(heading)
            y += 24
        }
        func place(_ group: SettingsGroup) {
            group.frame = NSRect(x: inset, y: y, width: inner, height: group.height)
            root.addSubview(group)
            y += group.height + 26
        }

        section("General")
        let general = SettingsGroup()
        general.addRow("Appearance", appearance, width: 210)
        general.addRow("Reopen tabs from last time", restore, width: 40)
        place(general)

        section("Tab Bar")
        let cardWidth = (inner - 16) / 2
        for (i, card) in cards.enumerated() {
            card.frame = NSRect(x: inset + CGFloat(i) * (cardWidth + 16), y: y, width: cardWidth, height: 136)
            card.choose = { Preferences.tabBarStyle = card.style }
            root.addSubview(card)
        }
        y += 136 + 26

        section("Reading")
        let reading = SettingsGroup()
        reading.addRow("Layout for new tabs", layoutPicker, width: 210)
        reading.addRow("Space between pages", pageSpacing, width: 210)
        reading.addRow("Space between thumbnails", thumbSpacing, width: 210)
        place(reading)

        window.setContentSize(NSSize(width: width, height: y + 2))
        window.contentView = root

        appearance.change = { Preferences.appearance = AppearanceChoice.allCases[$0] }
        restore.target = self
        restore.action = #selector(toggleRestore)
        layoutPicker.controlSize = .regular
        layoutPicker.target = self
        layoutPicker.action = #selector(pickLayout)
        for style in ReadingLayout.allCases {
            layoutPicker.addItem(withTitle: style.rawValue)
            layoutPicker.lastItem?.image = NSImage(systemSymbolName: style.symbol, accessibilityDescription: nil)
        }
        pageSpacing.change = { Preferences.pageGap = Preferences.pageGaps[$0].1 }
        thumbSpacing.change = { Preferences.previewGap = Preferences.previewGaps[$0].1 }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: Preferences.didChange, object: nil)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    func show() {
        refresh()
        if window?.isVisible != true { window?.center() }
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleRestore() { Preferences.restoreTabs = restore.state == .on }
    @objc private func pickLayout() {
        let i = layoutPicker.indexOfSelectedItem
        if ReadingLayout.allCases.indices.contains(i) { Preferences.defaultLayout = ReadingLayout.allCases[i] }
    }

    /// Shows the stored values, including changes made elsewhere (the layout menu's spacing).
    @objc private func refresh() {
        for card in cards {
            card.chosen = card.style == Preferences.tabBarStyle
            card.setAccessibilityValue(card.chosen)
        }
        appearance.select(AppearanceChoice.allCases.firstIndex(of: Preferences.appearance) ?? 0, animated: false)
        restore.state = Preferences.restoreTabs ? .on : .off
        layoutPicker.selectItem(at: ReadingLayout.allCases.firstIndex(of: Preferences.defaultLayout) ?? 0)
        pageSpacing.select(Preferences.pageGaps.firstIndex { $0.1 == Preferences.pageGap } ?? 1, animated: false)
        thumbSpacing.select(Preferences.previewGaps.firstIndex { $0.1 == Preferences.previewGap } ?? 1, animated: false)
    }
}
