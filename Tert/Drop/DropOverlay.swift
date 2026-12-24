import AppKit

/// Covers the whole window and receives every file, tab or pane dragged over it. It has to sit on top:
/// PDFKit's page view and image views accept file drags themselves, so a file dropped on a
/// page would never reach a view behind them. Clicks and scrolling pass straight through.
final class DropOverlay: NSView {
    override var isFlipped: Bool { true }

    /// What a drop at a point would do. Nil refuses it there.
    var target: (_ point: NSPoint, _ payload: DropPayload) -> DropTarget? = { _, _ in nil }
    /// The target changed. Nil when the drag left or ended.
    var targeted: (DropTarget?) -> Void = { _ in }
    var dropped: (DropPayload, FilePlacement) -> Void = { _, _ in }

    private let highlight = DropHighlight()
    private let hint = DropHint()
    private var payload: DropPayload?
    private(set) var current: DropTarget?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL, DropPayload.paneType, DropPayload.tabType])
        for view in [highlight, hint] {
            view.alphaValue = 0
            view.isHidden = true
            addSubview(view)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    // MARK: Dragging

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        payload = payload(of: sender)
        return draggingUpdated(sender)
    }

    private func payload(of drag: NSDraggingInfo) -> DropPayload? {
        let pasteboard = drag.draggingPasteboard
        if let pane = pasteboard.string(forType: DropPayload.paneType).flatMap(Int.init) {
            // The number only means something in the window the pane came from.
            guard let source = drag.draggingSource as? NSView, source.window === window else { return nil }
            return .pane(pane)
        }
        if let id = pasteboard.string(forType: DropPayload.tabType).flatMap(UUID.init) { return .tab(id) }
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let dragged = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        let files = dragged.filter(Importer.canOpen)
        return files.isEmpty ? nil : .files(files)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let point = convert(sender.draggingLocation, from: nil)
        guard let payload, window?.attachedSheet == nil, let next = target(point, payload) else {
            finish(landing: false)
            return []
        }
        if next != current { move(to: next, from: point) }
        if case .files = payload { return .copy }
        return .move
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { finish(landing: false) }
    override func draggingEnded(_ sender: NSDraggingInfo) {
        finish(landing: false)
        payload = nil
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let current, let payload else { return false }
        finish(landing: true)
        dropped(payload, current.placement)
        return true
    }

    // MARK: Animation

    /// Slides and reshapes the one highlight, so moving between targets reads as a single motion.
    private func move(to next: DropTarget, from point: NSPoint) {
        if current == nil {
            // Grow out of the pointer the first time.
            highlight.frame = NSRect(x: point.x - 60, y: point.y - 40, width: 120, height: 80)
            highlight.round(to: 24, animated: false)
            highlight.isHidden = false
        }
        let hintWasHidden = current?.hint == nil
        current = next
        targeted(next)

        if let text = next.hint {
            hint.show(text)
            if hintWasHidden {
                hint.frame = hintFrame(centeredAt: point, in: next.frame)
                hint.isHidden = false
            }
        }
        highlight.round(to: next.radius, animated: true)
        Motion.run(Motion.standard) {
            highlight.animator().frame = next.frame
            highlight.animator().alphaValue = 1
            hint.animator().alphaValue = next.hint == nil ? 0 : 1
            if next.hint != nil {
                let center = NSPoint(x: next.frame.midX, y: next.frame.midY)
                hint.animator().frame = hintFrame(centeredAt: center, in: next.frame)
            }
        }
    }

    private func hintFrame(centeredAt center: NSPoint, in frame: NSRect) -> NSRect {
        let width = min(hint.preferredWidth, 360, max(0, frame.width - 32))
        let left = (center.x - width / 2).rounded()
        let top = (center.y - DropHint.height / 2).rounded()
        return NSRect(x: left, y: top, width: width, height: DropHint.height)
    }

    /// A drop spreads outward as the file opens. Leaving shrinks back.
    private func finish(landing: Bool) {
        guard let last = current else { return }
        current = nil
        targeted(nil)
        let spread: CGFloat = landing ? 10 : -10
        Motion.run(landing ? Motion.standard : Motion.quick, {
            highlight.animator().frame = last.frame.inset(-spread, -spread)
            highlight.animator().alphaValue = 0
            hint.animator().alphaValue = 0
        }, completion: { [weak self] in
            // The drag may have come back while this was fading.
            guard let self, self.current == nil else { return }
            self.highlight.isHidden = true
            self.hint.isHidden = true
        })
    }
}
