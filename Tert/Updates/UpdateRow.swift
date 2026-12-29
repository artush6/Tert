import AppKit

/// The row in Settings that says where this copy stands, with the one or two things to do about it.
final class UpdateRow: Surface {
    private let updates: UpdateChecker
    private let title = label("", 13, color: .ink)
    private let detail = label("", 11, color: .secondaryLabelColor)
    private let secondary = Button(nil, "")
    private let primary = Button(nil, "")

    init(_ updates: UpdateChecker) {
        self.updates = updates
        super.init(frame: .zero)
        for text in [title, detail] {
            text.alignment = .left
            text.lineBreakMode = .byTruncatingTail
        }
        for button in [secondary, primary] { button.backing = .tabFill }
        [title, detail, secondary, primary].forEach { addSubview($0) }
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: UpdateChecker.didChange, object: updates)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc func refresh() {
        let current = "Version \(updates.currentVersion)"
        if let version = updates.newVersion, updates.downloadStarted {
            show("Tert \(version) is downloading", "Quit Tert and drag in the new one.",
                 ("Download Again", { [updates] in updates.download() }), ("Quit Tert", { NSApp.terminate(nil) }))
        } else if let version = updates.newVersion {
            show("Tert \(version) is available", "You have \(updates.currentVersion).",
                 ("What’s New", { [updates] in updates.openNotes() }), ("Download", { [updates] in updates.download() }))
        } else {
            let check = { [updates] in updates.checkNow() }
            switch updates.status {
            case .checking: show("Checking for updates…", current)
            case .failed: show("Couldn’t check for updates", "GitHub can’t be reached.", nil, ("Try Again", check))
            case .upToDate: show("Tert is up to date", "\(current) · \(lastChecked)", nil, ("Check Now", check))
            case .idle: show("Updates", "\(current) · \(lastChecked)", nil, ("Check Now", check))
            }
        }
    }

    private var lastChecked: String {
        guard let date = updates.lastChecked else { return "Not checked yet" }
        guard Date().timeIntervalSince(date) >= 60 else { return "Checked just now" }
        return "Checked \(date.formatted(.relative(presentation: .named)))"
    }

    private typealias Choice = (title: String, action: () -> Void)
    private func show(_ text: String, _ note: String, _ second: Choice? = nil, _ first: Choice? = nil) {
        title.stringValue = text
        detail.stringValue = note
        for (button, choice) in [(secondary, second), (primary, first)] {
            button.isHidden = choice == nil
            guard let choice else { continue }
            button.setTitle(choice.title)
            button.setAccessibilityLabel(choice.title)
            button.toolTip = nil
            button.invoke = choice.action
        }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        var right = bounds.width
        for button in [primary, secondary] where !button.isHidden {
            let width = ceil(button.attributedTitle.size().width) + 26
            button.frame = NSRect(x: right - width, y: (bounds.height - 28) / 2, width: width, height: 28)
            right -= width + 8
        }
        let room = max(0, right - 8)
        title.frame = NSRect(x: 0, y: 7, width: room, height: 17)
        detail.frame = NSRect(x: 0, y: 24, width: room, height: 15)
    }
}
