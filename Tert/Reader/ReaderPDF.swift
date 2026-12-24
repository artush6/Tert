import AppKit
import PDFKit

/// PDFKit's view with two additions: room around the pages for the floating glass
/// controls (`insets`), and vertical mouse wheels scrolling sideways in horizontal mode.
final class ReaderPDF: PDFView {
    /// Space the floating header and page controls cover. Pages scroll under it.
    var insets = NSEdgeInsetsZero { didSet { applyInsets() } }

    private var scroller: NSScrollView? {
        documentView?.enclosingScrollView ?? subviews.compactMap { $0 as? NSScrollView }.first
    }
    override func layout() {
        super.layout()
        applyInsets()
    }
    /// Pushes `insets` into PDFKit's scroll view. Call after changing the document,
    /// because PDFKit only creates its scroll view's document view once it has pages.
    func applyInsets() {
        guard let scroll = scroller else { return }
        scroll.automaticallyAdjustsContentInsets = false
        let current = scroll.contentInsets
        if current.top != insets.top || current.bottom != insets.bottom || current.left != insets.left || current.right != insets.right {
            scroll.contentInsets = insets
            scroll.scrollerInsets = insets
        }
    }

    /// PDFKit puts the page at the very top of the scroll view and ignores the top inset,
    /// which would leave it under the header. Nudge it down to sit just below the inset.
    override func go(to page: PDFPage) {
        super.go(to: page)
        guard insets.top > 0, displayDirection == .vertical, let scroll = scroller else { return }
        layoutDocumentView()
        let rect = convert(page.bounds(for: displayBox), from: page)
        let top = bounds.height - rect.maxY
        let wanted = insets.top + pageBreakMargins.top
        let delta = wanted - top
        guard delta > 0.5 else { return }
        let clip = scroll.contentView
        var origin = clip.bounds.origin
        origin.y += clip.isFlipped ? -delta : delta
        clip.scroll(to: origin)
        scroll.reflectScrolledClipView(clip)
    }

    /// The point of the document just below the header, where reading continues.
    ///
    /// PDFKit's `currentDestination` can't be used for this. It measures from the bottom inset
    /// while `go(to:)` measures from the top one, so saving and restoring would move the page.
    var spot: PDFDestination? {
        let line = NSPoint(x: bounds.minX, y: bounds.maxY - insets.top)
        // Look past the page gap, or a page resting below the header would count as the one before.
        let reach = pageBreakMargins.top * max(1, scaleFactor) + 1
        guard let page = page(for: NSPoint(x: line.x + reach, y: line.y - reach), nearest: true) else { return nil }
        return PDFDestination(page: page, at: convert(line, to: page))
    }

    /// Scrolls so that a saved `spot` sits just below the header again.
    func restore(_ spot: PDFDestination) {
        go(to: spot)
        guard let scroll = scroller, let page = spot.page else { return }
        let clip = scroll.contentView
        let line = NSPoint(x: bounds.minX, y: bounds.maxY - insets.top)
        let landedY = clip.convert(convert(spot.point, from: page), from: self).y
        let wantedY = clip.convert(line, from: self).y
        var target = clip.bounds
        target.origin.y += landedY - wantedY
        clip.scroll(to: clip.constrainBoundsRect(target).origin)
        scroll.reflectScrolledClipView(clip)
    }

    override func scrollWheel(with event: NSEvent) {
        // A regular vertical mouse wheel should also work in sideways mode.
        if displayDirection == .horizontal, abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX),
           let scroll = scroller, scroll.documentVisibleRect.height >= (documentView?.bounds.height ?? 0) - 2 {
            var origin = scroll.contentView.bounds.origin
            origin.x -= event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 34)
            scroll.contentView.scroll(to: origin)
            scroll.reflectScrolledClipView(scroll.contentView)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
