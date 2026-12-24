import AppKit

/// Draws an arrangement as a small outline, for menus and the split button.
/// SF Symbols only cover a few layouts, and this shows the real one.
enum SplitIcon {
    static func image(_ arrangement: SplitArrangement) -> NSImage {
        let size = NSSize(width: 20, height: 16)
        let image = NSImage(size: size, flipped: true) { bounds in
            let outline = bounds.inset(1.5, 2)
            let shape = NSBezierPath(roundedRect: outline, xRadius: 2.5, yRadius: 2.5)
            shape.lineWidth = 1.2
            NSColor.black.setStroke()
            shape.stroke()
            NSColor.black.setFill()
            // Equal shares keep the icon legible whatever the real sizes are.
            for divider in arrangement.evened().measure(in: outline).dividers { divider.frame.fill() }
            return true
        }
        image.isTemplate = true
        return image
    }
}
