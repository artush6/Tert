import AppKit
import PDFKit

/// The thumbnails in the side bar. Only visible pages get a view, and thumbnails render
/// one per run-loop turn into a small cache, so long documents stay light.
final class Previews: Surface {
    var navigate: (Int) -> Void = { _ in }
    private let scroll = NSScrollView()
    private let stack = Surface()
    private weak var document: PDFDocument?
    private var selected = -1
    private var cells: [Int: PageThumbnail] = [:]
    private var cache = NSCache<NSNumber, NSImage>()
    private var gap = Preferences.previewGap
    private var cellHeight: CGFloat = 0
    private var stride: CGFloat { cellHeight + gap }
    /// A page's width follows the side bar's, so dragging its edge resizes the thumbnails.
    private var pageWidth: CGFloat { max(80, bounds.width - 2 * sideMargin) }
    private let sideMargin: CGFloat = 50
    private var aspect: CGFloat = 0.75
    private var lastWidth: CGFloat = 0
    private var renderedWidth: CGFloat = 0
    private var drawing = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        scroll.documentView = stack
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(populate),
            name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        cache.totalCostLimit = 16 * 1024 * 1024
        cache.countLimit = 48
        addSubview(scroll)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Picks up the thumbnail spacing from Settings.
    func applyGap() {
        guard gap != Preferences.previewGap else { return }
        gap = Preferences.previewGap
        lastWidth = 0
        needsLayout = true
    }

    func connect(_ doc: PDFDocument?) {
        guard doc !== document || doc == nil && !cells.isEmpty else { return }
        document = doc
        selected = -1
        cache.removeAllObjects()
        cells.values.forEach { $0.removeFromSuperview() }
        cells.removeAll()
        lastWidth = 0
        if let box = doc?.page(at: 0)?.bounds(for: .cropBox) {
            aspect = max(0.5, min(1.8, box.width / max(1, box.height)))
        }
        needsLayout = true
    }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        guard w > 80, h > 45 else { return }
        scroll.frame = bounds
        let resized = lastWidth != w
        if w - renderedWidth > 38 {
            renderedWidth = w
            cache.removeAllObjects()
            cells.values.forEach { $0.image.image = nil }
        }
        lastWidth = w
        cellHeight = (pageWidth / aspect).rounded() + PageThumbnail.surrounding.height
        stack.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width,
                             height: max(scroll.contentSize.height, CGFloat(document?.pageCount ?? 0) * stride + 20))
        if resized, selected >= 0 { stack.scrollToVisible(rect(selected)) }
        populate()
    }
    private func rect(_ i: Int) -> NSRect {
        NSRect(x: 0, y: 2 + CGFloat(i) * stride, width: max(1, stack.bounds.width), height: cellHeight)
    }
    func highlight(_ i: Int) {
        guard document != nil, i != selected else { return }
        cells[selected]?.current = false
        selected = i
        cells[i]?.current = true
        guard cellHeight > 0, !isHidden else { return }
        // Glide to the current page when it's out of view instead of jumping.
        let target = rect(i).insetBy(dx: 0, dy: -12)
        let visible = scroll.documentVisibleRect
        guard !visible.contains(target) else { return }
        let y = target.minY < visible.minY ? target.minY : target.maxY - visible.height
        let clamped = max(0, min(y, stack.bounds.height - visible.height))
        Motion.run(Motion.open) { scroll.contentView.animator().setBoundsOrigin(NSPoint(x: 0, y: clamped)) }
        scroll.reflectScrolledClipView(scroll.contentView)
    }
    /// The current page may have changed while the contents were showing.
    override func viewDidUnhide() {
        super.viewDidUnhide()
        lastWidth = 0
        needsLayout = true
    }
    @objc private func populate() {
        guard let doc = document, cellHeight > 0, !isHiddenOrHasHiddenAncestor else { return }
        let visible = scroll.documentVisibleRect
        let first = max(0, Int(visible.minY / stride) - 1)
        let end = min(doc.pageCount, Int(visible.maxY / stride) + 2)
        guard first < end else { return }
        for (i, cell) in cells where !(first..<end).contains(i) {
            cell.removeFromSuperview()
            cells[i] = nil
        }
        for i in first..<end {
            if let cell = cells[i] { cell.frame = rect(i); cell.pageWidth = pageWidth; continue }
            let cell = PageThumbnail(frame: rect(i))
            cell.aspect = aspect
            cell.pageWidth = pageWidth
            cell.caption.stringValue = String(i + 1)
            cell.setAccessibilityLabel("Page \(i + 1)")
            cell.choose = { [weak self] in self?.navigate(i) }
            cell.current = i == selected
            cell.image.image = cache.object(forKey: NSNumber(value: i))
            cells[i] = cell
            stack.addSubview(cell)
        }
        schedulePreview()
    }

    // One visible thumbnail per run loop. Recheck visibility before doing any work.
    private func schedulePreview() {
        guard !drawing, cells.values.contains(where: { $0.image.image == nil }) else { return }
        drawing = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.drawing = false
            guard let i = self.cells.keys.sorted().first(where: { self.cells[$0]?.image.image == nil }),
                  let page = self.document?.page(at: i) else { return }
            let size = max(200, min(720, self.pageWidth * (self.window?.backingScaleFactor ?? 2)))
            let image = page.thumbnail(of: NSSize(width: size, height: size * 1.65), for: .cropBox)
            let cost = image.representations.reduce(0) { $0 + $1.pixelsWide * $1.pixelsHigh * 4 }
            self.cache.setObject(image, forKey: NSNumber(value: i), cost: max(1, cost))
            if let cell = self.cells[i] {
                cell.image.image = image
            }
            self.schedulePreview()
        }
    }
}
