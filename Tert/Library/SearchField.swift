import AppKit

/// Finds documents by name: a magnifying glass that opens into a field when it is used.
final class SearchField: Surface, NSTextFieldDelegate {
    static let openWidth: CGFloat = 220
    let button = Button("magnifyingglass", "Find Document  ⌘F")
    let input = NSTextField()
    var changed: (String) -> Void = { _ in }
    /// It opened or closed.
    var resized: () -> Void = {}
    private(set) var isOpen = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
        button.isQuiet = true
        button.style = .clear
        button.invoke = { [weak self] in self?.setOpen(true) }
        button.hovered = { [weak self] over in
            guard let self, !self.isOpen else { return }
            self.fade(to: over ? .hoverFill : .clear)
        }
        input.placeholderString = "Find"
        input.isBezeled = false
        input.drawsBackground = false
        input.focusRingType = .none
        input.font = .systemFont(ofSize: 13)
        input.textColor = .ink
        input.usesSingleLineMode = true
        input.cell?.isScrollable = true
        input.alphaValue = 0
        input.isEnabled = false
        input.delegate = self
        input.setAccessibilityLabel("Find Document")
        [input, button].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }

    var text: String { input.stringValue.trimmingCharacters(in: .whitespaces) }

    func setOpen(_ open: Bool) {
        if open == isOpen {
            if open { window?.makeFirstResponder(input) }
            return
        }
        isOpen = open
        input.isEnabled = open
        input.transition(to: open ? 1 : 0, duration: Motion.open)
        fade(to: open ? .selectedFill : .clear, border: open ? .selectedEdge : nil)
        if open {
            window?.makeFirstResponder(input)
        } else {
            window?.makeFirstResponder(nil)
            input.stringValue = ""
            changed("")
        }
        resized()
    }

    func controlTextDidChange(_ notification: Notification) { changed(text) }
    func controlTextDidEndEditing(_ notification: Notification) { if text.isEmpty { setOpen(false) } }

    override func layout() {
        super.layout()
        radius = Shape.radius(for: bounds.size)
        button.frame = NSRect(x: 0, y: 0, width: 36, height: bounds.height)
        input.frame = NSRect(x: 36, y: (bounds.height - 17) / 2, width: Self.openWidth - 48, height: 17)
    }
}
