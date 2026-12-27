import AppKit

/// One document in the library: its first page, name and folder, and a bookmark when pinned.
/// The bookmark also shows under the pointer, to pin the document.
final class DocumentCard: NSView {
    override var isFlipped: Bool { true }
    let entry: ReadingHistory.Entry
    let open = Button(nil, "Open")
    let pin = Button(nil, "Pin")
    /// The picture has another shape than expected.
    var reshaped: (CGFloat) -> Void = { _ in }
    /// Lies under the cover, which clips its picture and would cut its own shadow off.
    private let coverShadow = Surface()
    private let cover = Surface()
    private let artwork = NSImageView()
    /// Shown for files without a picture, such as LaTeX sources.
    private let kind: NSTextField
    private let name: NSTextField
    private let detail: NSTextField
    private let isPinned: Bool
    private var loading: Operation?
    private var isLoaded = false

    init(_ entry: ReadingHistory.Entry, isPinned: Bool, detail text: String) {
        self.entry = entry
        self.isPinned = isPinned
        let url = entry.url
        name = label(url.deletingPathExtension().lastPathComponent, 13, weight: .medium, color: .ink)
        detail = label(text, 12, color: .secondaryLabelColor)
        kind = label(url.pathExtension.uppercased(), 13, weight: .medium, color: .tertiaryLabelColor)
        super.init(frame: .zero)
        [name, detail].forEach { $0.alignment = .left }
        cover.fill = .gray(1, 0.16)
        cover.border = .pageEdge
        cover.radius = 4
        cover.clipsToBounds = true
        artwork.imageScaling = .scaleAxesIndependently
        artwork.alphaValue = 0
        kind.isHidden = true
        open.style = .clear
        open.bounces = false
        open.toolTip = url.path
        open.setAccessibilityLabel(url.lastPathComponent)
        open.hovered = { [weak self] in self?.showPin($0) }
        pin.style = .clear
        pin.setIcon(isPinned ? "bookmark.fill" : "bookmark", size: 15, weight: .medium)
        pin.contentTintColor = isPinned ? .bookmark : NSColor(white: 0.45, alpha: 1)
        pin.toolTip = isPinned ? "Unpin" : "Pin"
        pin.setAccessibilityLabel(pin.toolTip)
        pin.alphaValue = isPinned ? 1 : 0
        // The view's own property, because AppKit resets a shadow set directly on its layer.
        let softShadow = NSShadow()
        softShadow.shadowColor = NSColor.black.withAlphaComponent(0.1)
        softShadow.shadowBlurRadius = 9
        coverShadow.shadow = softShadow
        [coverShadow, cover, name, detail, open, pin].forEach { addSubview($0) }
        [kind, artwork].forEach { cover.addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { loading?.cancel() }

    private func showPin(_ over: Bool) {
        if !isPinned { pin.transition(to: over ? 1 : 0) }
        cover.fade(to: cover.fill, border: over ? .dropEdge : .pageEdge)
    }

    // MARK: Picture

    func loadPicture() {
        guard !isLoaded else { return }
        isLoaded = true
        if let picture = CoverPictures.cached(entry.url) {
            artwork.image = picture
            artwork.alphaValue = 1
        } else {
            loading = CoverPictures.load(entry.url) { [weak self] in self?.show($0) }
        }
    }

    private func show(_ picture: NSImage?) {
        guard let picture, picture.size.width > 0, picture.size.height > 0 else {
            kind.isHidden = false
            return
        }
        artwork.image = picture
        artwork.transition(to: 1, duration: Motion.open)
        let aspect = picture.size.width / picture.size.height
        if abs(aspect - (entry.aspect ?? ReadingHistory.usualAspect)) > 0.02 { reshaped(aspect) }
    }

    override func layout() {
        super.layout()
        let page = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - CoverLayout.titleHeight)
        open.frame = bounds
        coverShadow.frame = page
        coverShadow.layer?.shadowPath = CGPath(roundedRect: coverShadow.bounds, cornerWidth: cover.radius, cornerHeight: cover.radius, transform: nil)
        cover.frame = page
        artwork.frame = cover.bounds
        kind.frame = NSRect(x: 0, y: page.midY - 9, width: page.width, height: 18)
        name.frame = NSRect(x: 0, y: page.maxY + 10, width: bounds.width, height: 17)
        detail.frame = NSRect(x: 0, y: page.maxY + 28, width: bounds.width, height: 16)
        pin.frame = NSRect(x: page.width - 36, y: 0, width: 30, height: 30)
    }
}
