import AppKit
import PDFKit

/// The small picture of a page beside the open marks. It glides from row to row.
final class PagePreview: NSView {
    private let shape = Floating()
    private let image = NSImageView()
    private let cache = NSCache<PDFPage, NSImage>()
    private var page: PDFPage?
    private let width: CGFloat = 118

    override init(frame: NSRect) {
        super.init(frame: frame)
        cache.countLimit = 20
        shape.cornerRadius = 4
        image.imageScaling = .scaleAxesIndependently
        addSubview(shape)
        shape.content.addSubview(image)
        alphaValue = 0
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Places the picture's right edge at `point`, centered on it but inside `area`.
    func show(_ new: PDFPage, at point: NSPoint, within area: NSRect) {
        let box = new.bounds(for: .cropBox)
        let height = min(area.height, (width * box.height / max(1, box.width)).rounded())
        let top = min(max(area.minY, point.y - height / 2), area.maxY - height)
        let target = NSRect(x: point.x - width, y: top.rounded(), width: width, height: height)
        shape.frame = NSRect(origin: .zero, size: target.size)
        image.frame = shape.bounds.insetBy(dx: 1, dy: 1)
        if alphaValue < 0.1 {
            frame = target
            transition(to: 1)
        } else {
            Motion.run(Motion.open) { animator().frame = target }
        }
        page = new
        image.image = cache.object(forKey: new)
        guard image.image == nil else { return }
        // Draw after this event, and only if the pointer is still on the same row.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.page === new else { return }
            let scale = self.window?.backingScaleFactor ?? 2
            let size = NSSize(width: target.width * scale, height: target.height * scale)
            let picture = new.thumbnail(of: size, for: .cropBox)
            self.cache.setObject(picture, forKey: new)
            self.image.image = picture
        }
    }

    func hide() {
        page = nil
        transition(to: 0)
    }
}
