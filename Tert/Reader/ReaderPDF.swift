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
