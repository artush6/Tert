import AppKit

/// Draws a page layout as a few small pages, for the layout menu.
enum ReadingLayoutIcon {
    static let size = NSSize(width: 34, height: 30)

    static func image(_ layout: ReadingLayout) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.black.setStroke()
            for page in pages(layout) {
                let shape = NSBezierPath(roundedRect: page, xRadius: 1.8, yRadius: 1.8)
                shape.lineWidth = 1.3
                shape.stroke()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func pages(_ layout: ReadingLayout) -> [NSRect] {
        func page(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> NSRect {
            NSRect(x: x, y: y, width: width, height: height)
        }
        switch layout {
        case .vertical: return [page(9, 1, 16, 12.5), page(9, 16.5, 16, 12.5)]
        case .horizontal: return [page(1, 8, 9, 14), page(12.5, 8, 9, 14), page(24, 8, 9, 14)]
        case .page: return [page(9, 4, 16, 22)]
        case .spread: return [page(3, 6, 14, 18), page(17, 6, 14, 18)]
        // The cover stands alone where the right-hand pages are.
        case .book: return [page(17, 1, 10, 12.5), page(7, 16.5, 10, 12.5), page(17, 16.5, 10, 12.5)]
        case .pairs: return [page(7, 1, 10, 12.5), page(17, 1, 10, 12.5), page(7, 16.5, 10, 12.5), page(17, 16.5, 10, 12.5)]
        }
    }
}
