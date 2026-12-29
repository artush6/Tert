import AppKit

/// The Settings window (⌘,): General, Tab Bar, Reading and Updates. Every control writes to
/// `Preferences`, which tells the reader to apply the change right away.
final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()
    private let appearance = Segments(AppearanceChoice.allCases.map(\.title))
    private let restore = NSSwitch()
    private let updates = UpdateRow(.shared)
    private let checksForUpdates = NSSwitch()
    private let sharesUsage = NSSwitch()
    private let cards = TabBarStyle.allCases.map(TabStyleCard.init)
    private let layoutPicker = Segments(ReadingLayout.allCases.map(\.rawValue), pictures: ReadingLayout.allCases.map { style in
        let picture = ReadingLayoutIcon.image(style)
        picture.size = NSSize(width: 20, height: 17.6)
        return picture
    })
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
        root.fill = .canvas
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
        general.addRow("Reopen tabs from last time", restore, width: restore.fittingSize.width)
        general.addRow("Share anonymous usage and crash reports", sharesUsage, width: sharesUsage.fittingSize.width)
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
        reading.addRow("Layout for new tabs", layoutPicker, width: 246)
        reading.addRow("Space between pages", pageSpacing, width: 210)
        reading.addRow("Space between thumbnails", thumbSpacing, width: 210)
        place(reading)

        section("Updates")
        let versions = SettingsGroup()
        versions.addRow(updates)
        versions.addRow("Check once a day", checksForUpdates, width: checksForUpdates.fittingSize.width)
        place(versions)

        window.setContentSize(NSSize(width: width, height: y + 2))
        window.contentView = root

        appearance.change = { Preferences.appearance = AppearanceChoice.allCases[$0] }
        restore.target = self
        restore.action = #selector(toggleRestore)
        checksForUpdates.target = self
        checksForUpdates.action = #selector(toggleUpdateChecks)
        sharesUsage.target = self
        sharesUsage.action = #selector(toggleUsage)
        sharesUsage.toolTip = "Which features are used and where Tert crashed, with a random number. Never your documents or their names."
        layoutPicker.change = { Preferences.defaultLayout = ReadingLayout.allCases[$0] }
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

    @objc private func toggleUpdateChecks() {
        Preferences.checkForUpdates = checksForUpdates.state == .on
        UpdateChecker.shared.checkIfDue()
    }

    @objc private func toggleUsage() { Preferences.sharesUsage = sharesUsage.state == .on }

    /// Shows the stored values, including changes made elsewhere (the layout menu's spacing).
    @objc private func refresh() {
        for card in cards {
            card.chosen = card.style == Preferences.tabBarStyle
            card.setAccessibilityValue(card.chosen)
        }
        appearance.select(AppearanceChoice.allCases.firstIndex(of: Preferences.appearance) ?? 0, animated: false)
        restore.state = Preferences.restoreTabs ? .on : .off
        checksForUpdates.state = Preferences.checkForUpdates ? .on : .off
        sharesUsage.state = Preferences.sharesUsage ? .on : .off
        updates.refresh()
        layoutPicker.select(ReadingLayout.allCases.firstIndex(of: Preferences.defaultLayout) ?? 0, animated: false)
        pageSpacing.select(Preferences.pageGaps.firstIndex { $0.1 == Preferences.pageGap } ?? 1, animated: false)
        thumbSpacing.select(Preferences.previewGaps.firstIndex { $0.1 == Preferences.previewGap } ?? 1, animated: false)
    }
}
