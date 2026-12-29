import AppKit

/// A rounded group of settings rows, like System Settings: a label on the left,
/// its control on the right, hairlines between rows.
final class SettingsGroup: Panel {
    static let rowHeight: CGFloat = 46
    /// A row without a label gives its view the whole width.
    private var rows: [(label: NSTextField?, control: NSView, width: CGFloat)] = []
    private var lines: [Surface] = []

    func addRow(_ title: String, _ control: NSView, width: CGFloat) {
        let text = label(title, 13, color: .ink)
        text.alignment = .left
        content.addSubview(text)
        add(text, control, width)
    }
    /// A row that draws its own text.
    func addRow(_ view: NSView) { add(nil, view, 0) }

    private func add(_ text: NSTextField?, _ control: NSView, _ width: CGFloat) {
        content.addSubview(control)
        if !rows.isEmpty {
            let line = Surface()
            line.fill = .divider
            content.addSubview(line)
            lines.append(line)
        }
        rows.append((text, control, width))
    }
    var height: CGFloat { CGFloat(rows.count) * Self.rowHeight }

    override func layout() {
        super.layout()
        let h = Self.rowHeight
        for (i, row) in rows.enumerated() {
            let y = CGFloat(i) * h
            guard let label = row.label else {
                row.control.frame = NSRect(x: 16, y: y, width: bounds.width - 30, height: h)
                continue
            }
            label.frame = NSRect(x: 16, y: y + (h - 17) / 2, width: bounds.width - row.width - 40, height: 17)
            let controlHeight = min(28, row.control.fittingSize.height > 0 ? max(22, row.control.fittingSize.height) : 28)
            row.control.frame = NSRect(x: bounds.width - 14 - row.width, y: y + ((h - controlHeight) / 2).rounded(),
                                       width: row.width, height: controlHeight)
        }
        for (i, line) in lines.enumerated() {
            line.frame = NSRect(x: 16, y: CGFloat(i + 1) * h, width: bounds.width - 32, height: 1)
        }
    }
}
