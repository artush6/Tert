import AppKit

/// The zoom percentage that flashes in the middle of a pane after ⌘+, ⌘− or ⌘0.
final class ZoomBadge: NSView {
    override var isFlipped: Bool { true }
    private let glass = Glass()
    private let value = label("", 19, weight: .medium, color: .ink)
    private var fade: DispatchWorkItem?

    override init(frame: NSRect) {
        super.init(frame: frame)
        value.font = .monospacedDigitSystemFont(ofSize: 19, weight: .medium)
        glass.cornerRadius = 18
        glass.content.addSubview(value)
        addSubview(glass)
        alphaValue = 0
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func layout() {
        super.layout()
        glass.frame = bounds
        value.frame = NSRect(x: 0, y: (bounds.height - 24) / 2, width: bounds.width, height: 24)
    }

    func show(_ scale: CGFloat) {
        fade?.cancel()
        value.stringValue = "\(Int((scale * 100).rounded()))%"
        if alphaValue < 0.5 { grow(from: 0.9, duration: Motion.quick) }
        transition(to: 1, duration: 0.1)
        let work = DispatchWorkItem { [weak self] in self?.transition(to: 0, duration: 0.3) }
        fade = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }
}
