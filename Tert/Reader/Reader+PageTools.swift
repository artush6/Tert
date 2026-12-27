import AppKit
import PDFKit

/// The page control and the page marks. Both belong to the active pane and move with it.
extension Reader {
    func setUpPageTools() {
        let control = pageControl
        control.number.delegate = self
        control.number.target = self
        control.number.action = #selector(jump)
        control.previous.invoke = { [weak self] in
            self?.pane.heldEntry = nil
            self?.pdf.goToPreviousPage(nil)
        }
        control.next.invoke = { [weak self] in
            self?.pane.heldEntry = nil
            self?.pdf.goToNextPage(nil)
        }
        control.minus.invoke = { [weak self] in self?.zoom(-1) }
        control.plus.invoke = { [weak self] in self?.zoom(1) }
        control.scale.invoke = { [weak self] in
            guard let self else { return }
            self.toggleMenu(under: self.pageControl.scale, width: 216) { [weak self] in self?.fillZoomMenu($0) }
        }
        control.openChanged = { [weak self] in self?.showPageTools() }
        pageMarks.choose = { [weak self] in self?.go(to: $0) }
        pageMarks.openChanged = { [weak self] in self?.showPageTools() }
    }

    /// Go → Go to Page. Works in focus mode too, where the control is hidden until now.
    func editPage() {
        guard tab != nil else { return }
        pageControl.editPage()
    }

    /// Opens a chapter with its heading just below the header.
    func go(to entry: ContentsEntry) {
        guard let page = pdf.document?.page(at: entry.page) else { return }
        if let top = entry.top {
            let air: CGFloat = 12
            // Keep the sideways position of a page that is wider than the pane.
            let left = pane.view.spot?.point.x ?? 0
            pane.view.restore(PDFDestination(page: page, at: NSPoint(x: left, y: top + air)))
        } else {
            pdf.go(to: page)
        }
        pane.heldEntry = entry
        root.window?.makeFirstResponder(pdf)
        followPages()
    }

    // MARK: Where they go

    /// The active pane inside `pages`. Measured rather than read from the view, because the
    /// pane's own frame lags behind while the side bar slides.
    private func activeFrame(in pages: NSRect) -> NSRect? {
        guard let tab else { return nil }
        let frames = tab.arrangement.measure(in: pages).panes
        return frames.indices.contains(tab.active) ? frames[tab.active] : nil
    }

    func placePageTools(in pages: NSRect, below headerBottom: CGFloat) {
        guard let tab, let frame = activeFrame(in: pages) else { return }
        let size = pageControl.openSize
        let distance: CGFloat = 16
        let margin = PageControlLayout.margin
        let origin = NSPoint(x: frame.maxX - distance + margin - size.width,
                             y: frame.maxY - distance + margin - size.height)
        set(pageControl, NSRect(origin: origin, size: size))

        let top = max(frame.minY, headerBottom)
        let height = frame.maxY - top
        let book = tab.views[tab.active].book
        let isRoomy = frame.width >= 330 && height >= 250
        let stops = isRoomy ? PageStops.make(pageCount: book.pdf.pageCount, contents: book.contents,
                                             pageLimit: PageMarks.pageLimit(forHeight: height)) : []
        pageMarks.isHidden = stops.isEmpty
        pageMarks.trailingInset = NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        // New marks don't know the current page yet.
        if pageMarks.show(stops, of: book.pdf) { followPages() }
        set(pageMarks, NSRect(x: frame.maxX - PageMarks.width, y: top, width: PageMarks.width, height: height))
    }

    /// Glides to another pane.
    func movePageTools() {
        animating = true
        Motion.run(Motion.move) { placePageTools(in: split.frame, below: immersive ? 0 : Self.barHeight) }
        animating = false
        followPages()
    }

    // MARK: In focus mode and full screen

    /// On the bare page they wait until the pointer comes near.
    func hoverPageTools(_ point: NSPoint) {
        let nearControl = pageControl.shapeFrame.insetBy(dx: -60, dy: -60).contains(point)
        let edge = NSRect(x: pageMarks.frame.maxX - 90, y: pageMarks.frame.minY, width: 90, height: pageMarks.frame.height)
        let nearMarks = edge.contains(point) && !nearControl
        guard nearControl != isNearPageControl || nearMarks != isNearPageMarks else { return }
        isNearPageControl = nearControl
        isNearPageMarks = nearMarks
        showPageTools()
    }

    func showPageTools(duration: TimeInterval = Motion.hover) {
        let showsControl = !immersive || isNearPageControl || pageControl.isOpen
        let showsMarks = !immersive || isNearPageMarks || pageMarks.isOpen
        pageControl.transition(to: showsControl ? 1 : 0, duration: duration)
        pageMarks.transition(to: showsMarks ? 1 : 0, duration: duration)
    }

    // MARK: Following the reader

    /// Marks the place being read in the side bar and at the edge. Scrolling calls this many
    /// times in a row, so it runs once per turn of the run loop.
    func followPages() {
        guard !isFollowing else { return }
        isFollowing = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isFollowing = false
            guard self.tab != nil else { return }
            self.pageMarks.paper = self.pane.view.paper
            guard let place = self.pane.readingPlace else { return }
            let held = self.pane.heldEntry
            self.pageMarks.follow(held: held, page: place.page, height: place.height)
            if !self.sidebar.isHidden { self.sidebar.follow(held: held, page: place.page, height: place.height) }
        }
    }
}
