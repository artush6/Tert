import AppKit
import PDFKit

/// The pictures of a tab that follow the pointer while it is dragged.
enum TabPreview {
    /// The tab's title, for dragging inside a window.
    static func title(_ name: String) -> NSImage {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingMiddle
        let text = NSAttributedString(string: name, attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.ink, .paragraphStyle: style
        ])
        let height = text.size().height
        let size = NSSize(width: min(240, text.size().width.rounded(.up) + 36), height: 30)
        return NSImage(size: size, flipped: true) { frame in
            fill(frame, radius: size.height / 2)
            text.draw(in: NSRect(x: 16, y: (size.height - height) / 2, width: size.width - 32, height: height))
            return true
        }
    }

    /// A small window with the tab's pages, shown once the tab leaves its window.
    static func window(_ tab: Tab) -> NSImage {
        let size = NSSize(width: 260, height: 184)
        let titleBar: CGFloat = 16
        let area = NSRect(x: 0, y: titleBar, width: size.width, height: size.height - titleBar)
        let frames = tab.arrangement.measure(in: area).panes
        let pages = zip(tab.views, frames).compactMap { position, frame -> (NSImage, NSRect)? in
            guard let page = position.book.pdf.page(at: position.index) else { return nil }
            let room = frame.inset(8, 6)
            let paper = page.bounds(for: .cropBox).size
            let scale = min(room.width / max(1, paper.width), room.height / max(1, paper.height))
            let fitted = NSSize(width: paper.width * scale, height: paper.height * scale)
            // Twice the size keeps it sharp on a Retina display.
            let image = page.thumbnail(of: NSSize(width: fitted.width * 2, height: fitted.height * 2), for: .cropBox)
            let origin = NSPoint(x: room.midX - fitted.width / 2, y: room.midY - fitted.height / 2)
            return (image, NSRect(origin: origin, size: fitted))
        }
        return NSImage(size: size, flipped: true) { frame in
            fill(frame, radius: 12)
            for index in 0..<3 {
                NSColor.tertiaryLabelColor.setFill()
                NSBezierPath(ovalIn: NSRect(x: 9 + CGFloat(index) * 9, y: 6, width: 5, height: 5)).fill()
            }
            for (image, place) in pages {
                image.draw(in: place, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            }
            return true
        }
    }

    private static func fill(_ frame: NSRect, radius: CGFloat) {
        let shape = NSBezierPath(roundedRect: frame.inset(0.5, 0.5), xRadius: radius, yRadius: radius)
        NSColor.canvas.withAlphaComponent(0.96).setFill()
        shape.fill()
        NSColor.dropEdge.setStroke()
        shape.stroke()
    }
}
