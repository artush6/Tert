import AppKit
import PDFKit

private final class Grip: NSView {
    var resize: (CGFloat) -> Void = { _ in }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }
    override func mouseDragged(with event: NSEvent) {
        if let parent = superview { resize(parent.convert(event.locationInWindow, from: nil).x) }
    }
}

private final class PreviewItem: Surface {
    let image = NSImageView()
    let caption = label("", 11)
    var choose: () -> Void = {}
    override init(frame: NSRect) {
        super.init(frame: frame)
        radius = 9
        image.imageScaling = .scaleProportionallyUpOrDown
        addSubview(image)
        addSubview(caption)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        image.frame = NSRect(x: 8, y: 8, width: bounds.width-16, height: bounds.height-34)
        caption.frame = NSRect(x: 0, y: bounds.height-21, width: bounds.width, height: 16)
    }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func mouseDown(with event: NSEvent) { choose() }
    override func accessibilityPerformPress() -> Bool { choose(); return true }
}

final class Previews: Surface {
    var resize: (CGFloat) -> Void = { _ in }
    var navigate: (Int) -> Void = { _ in }
    private let grip = Grip()
    private let scroll = NSScrollView()
    private let stack = Surface()
    private let small = Button("minus", "Smaller Previews")
    private let large = Button("plus", "Larger Previews")
    private let settings = Button("slider.horizontal.3", "Thumbnail Spacing")
    private weak var document: PDFDocument?
    private var selected = -1
    private var cells: [Int:PreviewItem] = [:]
    private var cache = NSCache<NSNumber, NSImage>()
    private var gap = CGFloat(UserDefaults.standard.object(forKey: "previewGap") as? Double ?? 14)
    private var cellHeight: CGFloat = 0
    private var stride: CGFloat { cellHeight + gap }
    private var aspect: CGFloat = 1.33
    private var lastWidth: CGFloat = 0
    private var renderedWidth: CGFloat = 0
    private var drawing = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        fill = .paper
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        scroll.documentView = stack
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(populate),
            name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        cache.totalCostLimit = 16*1024*1024
        cache.countLimit = 48
        [scroll,small,settings,large,grip].forEach { addSubview($0) }
        grip.resize = { [weak self] in self?.resize($0) }
        small.invoke = { [weak self] in guard let self else { return }; self.resize(self.bounds.width-36) }
        large.invoke = { [weak self] in guard let self else { return }; self.resize(self.bounds.width+36) }
        settings.invoke = { [weak self] in self?.spacingMenu() }
        for b in [small,large,settings] { if let symbol = b.image { b.image = symbol.withSymbolConfiguration(.init(pointSize: 12,weight: .regular)) } }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func spacingMenu() {
        let menu = NSMenu()
        for (title,value) in [("Compact",CGFloat(4)),("Regular",14),("Spacious",28)] {
            menu.option(title,checked: value == gap) { [weak self] in
                guard let self else { return }
                self.gap = value
                UserDefaults.standard.set(value,forKey:"previewGap")
                self.lastWidth = 0
                self.needsLayout = true
            }
        }
        menu.show(settings)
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
            aspect = max(0.55,min(1.65,box.height/max(1,box.width)))
        }
        needsLayout = true
    }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        guard w > 80, h > 45 else { return }
        scroll.frame = NSRect(x: 0,y: 0,width: w,height: h-39)
        grip.frame = NSRect(x: w-6,y: 0,width: 6,height: h)
        for (i,b) in [small,settings,large].enumerated() {
            b.frame = NSRect(x: w/2-49+CGFloat(i)*35,y: h-34,width: 28,height: 26)
        }
        let resized = lastWidth != w
        if w - renderedWidth > 38 {
            renderedWidth = w
            cache.removeAllObjects()
            cells.values.forEach { $0.image.image = nil }
        }
        lastWidth = w
        cellHeight = ((w-44)*aspect).rounded()+34
        stack.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width,
                              height: max(scroll.contentSize.height,CGFloat(document?.pageCount ?? 0)*stride + 32))
        if resized, selected >= 0 { stack.scrollToVisible(rect(selected)) }
        populate()
    }
    private func rect(_ i: Int) -> NSRect {
        NSRect(x: 14, y: 16+CGFloat(i)*stride, width: max(1,stack.bounds.width-28), height: cellHeight)
    }
    func highlight(_ i: Int) {
        guard document != nil, i != selected else { return }
        cells[selected]?.fill = .clear
        selected = i
        cells[i]?.fill = .labelColor.withAlphaComponent(0.09)
        if cellHeight > 0 { stack.scrollToVisible(rect(i)) }
    }
    @objc private func populate() {
        guard let doc = document, cellHeight > 0 else { return }
        let visible = scroll.documentVisibleRect
        let first = max(0,Int(visible.minY/stride)-1)
        let end = min(doc.pageCount, Int(visible.maxY/stride)+2)
        guard first < end else { return }
        for (i,cell) in cells where !(first..<end).contains(i) {
            cell.removeFromSuperview()
            cells[i] = nil
        }
        for i in first..<end {
            if let cell = cells[i] { cell.frame = rect(i); continue }
            let cell = PreviewItem(frame: rect(i))
            cell.caption.stringValue = String(i+1)
            cell.setAccessibilityLabel("Page \(i+1)")
            cell.choose = { [weak self] in self?.navigate(i) }
            cell.fill = i == selected ? .labelColor.withAlphaComponent(0.09) : .clear
            cell.image.image = cache.object(forKey: NSNumber(value:i))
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
            let size = max(200,min(720,(self.bounds.width-40)*(self.window?.backingScaleFactor ?? 2)))
            let image = page.thumbnail(of: NSSize(width: size,height: size*1.65),for: .cropBox)
            let cost = image.representations.reduce(0) { $0 + $1.pixelsWide*$1.pixelsHigh*4 }
            self.cache.setObject(image, forKey: NSNumber(value:i), cost: max(1,cost))
            self.cells[i]?.image.image = image
            self.schedulePreview()
        }
    }
}
