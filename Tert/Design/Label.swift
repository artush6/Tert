import AppKit

/// A one-line, non-editable label, centered and truncated in the middle.
func label(_ title: String, _ size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
    let v = NSTextField(labelWithString: title)
    v.font = .systemFont(ofSize: size, weight: weight)
    v.alignment = .center
    v.textColor = color
    v.lineBreakMode = .byTruncatingMiddle
    return v
}
