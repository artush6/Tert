import AppKit
import PDFKit

/// The floating thumbnail sidebar. Only visible pages get a view, and thumbnails render
/// one per run-loop turn into a small cache, so long documents stay light.
final class Previews: Panel {
    var resize: (CGFloat) -> Void = { _ in }
    var navigate: (Int) -> Void = { _ in }
    private let grip = Grip()
    private let scroll = NSScrollView()
    private let stack = Surface()
    private let footer = Surface()
    private let small = Button("minus", "Smaller Thumbnails")
    private let large = Button("plus", "Larger Thumbnails")
    private let settings = Button("slider.horizontal.3", "Thumbnail Spacing")
    private weak var document: PDFDocument?
    private var selected = -1
    private var cells: [Int: PageThumbnail] = [:]
    private var cache = NSCache<NSNumber, NSImage>()
    private var gap = Preferences.previewGap
    private var cellHeight: CGFloat = 0
    private var stride: CGFloat { cellHeight + gap }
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
        footer.edge = false
        [scroll, footer].forEach { content.addSubview($0) }
        [small, settings, large].forEach { footer.addSubview($0) }
        addSubview(grip)
        grip.resize = { [weak self] in self?.resize($0) }
        small.invoke = { [weak self] in guard let self else { return }; self.resize(self.bounds.width - 36) }
        large.invoke = { [weak self] in guard let self else { return }; self.resize(self.bounds.width + 36) }
        settings.invoke = { [weak self] in self?.spacingMenu() }
        small.setIcon("minus", size: 12, weight: .medium)
        large.setIcon("plus", size: 12, weight: .medium)
        settings.setIcon("slider.horizontal.3", size: 12, weight: .medium)
        for b in [small, large, settings] { b.contentTintColor = .secondaryLabelColor }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func spacingMenu() {
        let menu = NSMenu()
        for (title, value) in Preferences.previewGaps {
            menu.option(title, checked: value == gap) { Preferences.previewGap = value }
        }
        menu.show(settings)
    }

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
        scroll.frame = NSRect(x: 0, y: 0, width: w, height: h - 40)
        footer.frame = NSRect(x: 0, y: h - 40, width: w, height: 40)
        grip.frame = NSRect(x: w - 5, y: 0, width: 8, height: h)
        for (i, b) in [small, settings, large].enumerated() {
            b.frame = NSRect(x: (w / 2 - 48 + CGFloat(i) * 34).rounded(), y: 7, width: 28, height: 26)
        }
        let resized = lastWidth != w
        if w - renderedWidth > 38 {
            renderedWidth = w
            cache.removeAllObjects()
            cells.values.forEach { $0.image.image = nil }
        }
        lastWidth = w
        cellHeight = ((w - 44) / aspect).rounded() + 32
        stack.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width,
                             height: max(scroll.contentSize.height, CGFloat(document?.pageCount ?? 0) * stride + 24))
        if resized, selected >= 0 { stack.scrollToVisible(rect(selected)) }
        populate()
    }
    private func rect(_ i: Int) -> NSRect {
        NSRect(x: 10, y: 12 + CGFloat(i) * stride, width: max(1, stack.bounds.width - 20), height: cellHeight)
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
        Motion.run(Motion.standard) { scroll.contentView.animator().setBoundsOrigin(NSPoint(x: 0, y: clamped)) }
        scroll.reflectScrolledClipView(scroll.contentView)
    }
    @objc private func populate() {
        guard let doc = document, cellHeight > 0 else { return }
        let visible = scroll.documentVisibleRect
        let first = max(0, Int(visible.minY / stride) - 1)
        let end = min(doc.pageCount, Int(visible.maxY / stride) + 2)
        guard first < end else { return }
        for (i, cell) in cells where !(first..<end).contains(i) {
            cell.removeFromSuperview()
            cells[i] = nil
        }
        for i in first..<end {
            if let cell = cells[i] { cell.frame = rect(i); cell.aspect = aspect; continue }
            let cell = PageThumbnail(frame: rect(i))
            cell.aspect = aspect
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
            let size = max(200, min(720, (self.bounds.width - 40) * (self.window?.backingScaleFactor ?? 2)))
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
