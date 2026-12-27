import AppKit

/// A line of text to type in a `MenuPanel`, such as the name of a tab group. Return confirms it.
final class MenuField: Surface, NSTextFieldDelegate {
    let input = NSTextField()
    private let commit: (String) -> Void

    init(_ placeholder: String, value: String, _ commit: @escaping (String) -> Void) {
        self.commit = commit
        super.init(frame: .zero)
        fill = .hoverFill
        border = .selectedEdge
        input.placeholderString = placeholder
        input.stringValue = value
        input.isBezeled = false
        input.drawsBackground = false
        input.focusRingType = .none
        input.font = .systemFont(ofSize: 13)
        input.textColor = .ink
        input.usesSingleLineMode = true
        input.cell?.isScrollable = true
        input.setAccessibilityLabel(placeholder)
        input.delegate = self
        addSubview(input)
    }
    required init?(coder: NSCoder) { fatalError() }

    func submit() { commit(input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) }

    // The field's own action would also run when it loses focus.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard command == #selector(NSResponder.insertNewline(_:)) else { return false }
        submit()
        return true
    }

    override func layout() {
        super.layout()
        radius = Shape.radius(for: bounds.size)
        input.frame = NSRect(x: 13, y: (bounds.height - 17) / 2, width: bounds.width - 26, height: 17)
    }
}
