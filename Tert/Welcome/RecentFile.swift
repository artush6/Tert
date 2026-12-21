import AppKit
import QuickLookThumbnailing

/// One recent document on the welcome screen: a Quick Look preview, its name and folder,
/// and a pin that shows on hover. Works as a grid card or a list row.
final class RecentFile: Surface {
    let url: URL
    let preview = Surface()
    let artwork = NSImageView()
    let name = label("", 13, weight: .medium, color: .ink)
    let detail = label("", 11, color: .secondaryLabelColor)
    let pin = Button("pin", "Pin File")
    let open = Button(nil, "Open")
    var list = false { didSet { if list != oldValue { needsLayout = true } } }
    private var request: QLThumbnailGenerator.Request?
    private var pinned: Bool
    private var loaded = false

    init(url: URL, pinned: Bool) {
        self.url = url
        self.pinned = pinned
        super.init(frame: .zero)
        name.stringValue = url.deletingPathExtension().lastPathComponent
        let folder = url.deletingLastPathComponent().lastPathComponent
        detail.stringValue = [url.pathExtension.uppercased(), folder].filter { !$0.isEmpty }.joined(separator: "  ·  ")
        pin.setIcon(pinned ? "pin.fill" : "pin", size: 11, weight: .medium)
        pin.toolTip = pinned ? "Unpin File" : "Pin File"
        pin.setAccessibilityLabel(pin.toolTip)
        pin.alphaValue = pinned ? 1 : 0
        open.style = .clear
        open.bounces = false
        open.setAccessibilityLabel(url.lastPathComponent)
        open.toolTip = url.path
        open.hovered = { [weak self] in self?.hover($0) }
        artwork.image = NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil)
        artwork.symbolConfiguration = .init(pointSize: 26, weight: .ultraLight)
        artwork.contentTintColor = .tertiaryLabelColor
        artwork.imageScaling = .scaleProportionallyDown
        artwork.wantsLayer = true
        if let layer = artwork.layer {
            layer.shadowColor = NSColor.black.cgColor
            layer.shadowOpacity = 0
            layer.shadowRadius = 4
            layer.shadowOffset = CGSize(width: 0, height: -1.5)
        }
        preview.fill = .ink(0.04, 0.06)
        addSubview(preview)
        preview.addSubview(artwork)
        [name, detail, open, pin].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { if let request { QLThumbnailGenerator.shared.cancel(request) } }

    func loadThumbnail() {
        guard !loaded else { return }
        loaded = true
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 220, height: 220),
            scale: window?.backingScaleFactor ?? 2, representationTypes: .thumbnail)
        self.request = request
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] result, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.artwork.image = result.nsImage
                    self.artwork.imageScaling = .scaleProportionallyUpOrDown
                    self.artwork.contentTintColor = nil
                    self.artwork.layer?.shadowOpacity = 0.16
                    self.artwork.alphaValue = 0
                    self.artwork.transition(to: 1, duration: Motion.standard)
                } else {
                    self.artwork.image = NSWorkspace.shared.icon(forFile: self.url.path)
                }
                self.request = nil
            }
        }
    }

    private func hover(_ over: Bool) {
        if !pinned { pin.transition(to: over ? 1 : 0, duration: 0.12) }
        preview.fill = over ? .ink(0.07, 0.1) : .ink(0.04, 0.06)
        fill = list && over ? .hoverFill : .clear
    }

    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        guard w > 0 else { return }
        open.frame = bounds
        name.alignment = list ? .left : .center
        detail.alignment = name.alignment
        radius = list ? 10 : 0
        if list {
            preview.radius = 7
            preview.frame = NSRect(x: 8, y: 6, width: 40, height: h - 12)
            artwork.frame = preview.bounds.inset(4, 4)
            name.frame = NSRect(x: 62, y: h / 2 - 18, width: w - 120, height: 18)
            detail.frame = NSRect(x: 62, y: h / 2 + 2, width: w - 120, height: 15)
            pin.frame = NSRect(x: w - 38, y: (h - 26) / 2, width: 26, height: 26)
        } else {
            preview.radius = 14
            preview.frame = NSRect(x: 0, y: 0, width: w, height: h - 50)
            artwork.frame = preview.bounds.inset(18, 16)
            name.frame = NSRect(x: 4, y: h - 42, width: w - 8, height: 18)
            detail.frame = NSRect(x: 4, y: h - 22, width: w - 8, height: 15)
            pin.frame = NSRect(x: w - 32, y: 6, width: 26, height: 26)
        }
    }
}
