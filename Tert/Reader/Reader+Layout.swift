import AppKit

/// Every frame in the reader is set here, in flipped coordinates (top-left origin).
/// `place()` runs on each layout pass; `animateLayout()` runs it inside an animation
/// so the sidebar, header and page controls slide instead of jumping.
extension Reader {
    private var bar: CGFloat { Self.barHeight }
    /// Space between the glass groups and the window's edges.
    private var margin: CGFloat { HeaderLayout.margin }

    func animateLayout(_ completion: (() -> Void)? = nil) {
        animating = true
        Motion.run(Motion.standard, { place() }, completion: { [weak self] in
            self?.applyInsets()
            completion?()
        })
        animating = false
        applyInsets()
    }

    /// Sets a frame directly, or through the animator while `animateLayout()` runs.
    private func set(_ view: NSView, _ frame: NSRect, alpha: CGFloat? = nil) {
        if animating {
            view.animator().frame = frame
            if let alpha { view.animator().alphaValue = alpha }
        } else {
            view.frame = frame
            if let alpha { view.alphaValue = alpha }
        }
    }

    /// Where the header starts: just right of the window's traffic lights when they show.
    var leadingInset: CGFloat {
        guard !focused, !full, let zoom = root.window?.standardWindowButton(.zoomButton), !zoom.isHidden else { return margin }
        return zoom.convert(zoom.bounds, to: root).maxX + 14
    }

    func place() {
        let size = root.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        welcome.frame = root.bounds
        welcome.leading = leadingInset
        drop.frame = root.bounds

        // Leave room for the system menu when the full-screen controls appear.
        let top: CGFloat = full && immersive ? 32 : 0
        let headerTop = hiddenBars ? -bar - 12 : top
        let opacity: CGFloat = hiddenBars ? 0 : 1
        let frame = NSRect(x: 0, y: headerTop, width: size.width, height: bar)
        set(header, frame, alpha: opacity)
        var fadeFrame = frame
        fadeFrame.size.height += 6
        set(fade, fadeFrame, alpha: opacity)
        Motion.withoutAnimation { placeHeader() }
        placeSearch(right: size.width - margin, top: top + bar + 6)

        let left = placeSidebar(in: size, below: top + bar)
        let pages = NSRect(x: left, y: 0, width: max(1, size.width - left), height: size.height)
        set(split, pages)
        let toolsSize = NSSize(width: 328, height: 44)
        let toolsLeft = (pages.midX - toolsSize.width / 2).rounded()
        let toolsTop = hiddenBars ? size.height + 12 : size.height - toolsSize.height - 20
        let origin = NSPoint(x: toolsLeft, y: toolsTop)
        set(tools, NSRect(origin: origin, size: toolsSize), alpha: opacity)
        spinner.frame = NSRect(x: size.width - 30, y: size.height - 30, width: 16, height: 16)
        if !animating { applyInsets() }
    }

    private func placeSearch(right: CGFloat, top: CGFloat) {
        let width: CGFloat = 330
        searchBar.frame = NSRect(x: right - width, y: top, width: width, height: 40)
        search.frame = NSRect(x: 8, y: 6, width: 210, height: 28)
        for (index, button) in [searchPrev, searchNext, done].enumerated() {
            button.frame = NSRect(x: 226 + CGFloat(index) * 32, y: 6, width: 28, height: 28)
        }
    }

    /// Return the left edge of the pages after reserving a visible sidebar.
    private func placeSidebar(in size: NSSize, below headerBottom: CGFloat) -> CGFloat {
        let visible = thumbnails && !focused && tab != nil
        let minimumReaderSpace: CGFloat = 405
        let available = size.width - minimumReaderSpace
        let preferred = min(previewWidth, available)
        let width = max(124, preferred)
        let height = max(1, size.height - headerBottom - 14)
        let shown = NSRect(x: 10, y: headerBottom + 4, width: width, height: height)
        let hidden = shown.offsetBy(dx: -width - margin, dy: 0)
        set(sidebar, visible ? shown : hidden, alpha: visible ? 1 : 0)
        return visible ? shown.maxX + 6 : 0
    }

    func placeToolButtons() {
        prev.frame = NSRect(x: 8, y: 8, width: 30, height: 28)
        number.frame = NSRect(x: 41, y: 14, width: 38, height: 17)
        total.frame = NSRect(x: 83, y: 14, width: 44, height: 17)
        next.frame = NSRect(x: 128, y: 8, width: 30, height: 28)
        rule.frame = NSRect(x: 166, y: 14, width: 1, height: 16)
        minus.frame = NSRect(x: 175, y: 8, width: 30, height: 28)
        scale.frame = NSRect(x: 207, y: 8, width: 78, height: 28)
        plus.frame = NSRect(x: 289, y: 8, width: 30, height: 28)
    }

    var headerLayout: HeaderLayout {
        HeaderLayout(width: root.bounds.width, leadingInset: leadingInset,
                     backingScale: root.window?.backingScaleFactor ?? 1)
    }

    private func placeHeader() {
        let layout = headerLayout
        navGroup.frame = layout.navigation
        viewGroup.frame = layout.actions

        let room = layout.stripRoom
        let resized = room != builtStripRoom
        if resized { layoutTabItems(in: room, animated: false) }

        let overflow = tabLine.frame.width > room
        let wide = Preferences.tabBarStyle == .wide
        let shown = wide ? room : min(room, tabLine.frame.width)
        let overflowWidth: CGFloat = overflow ? 28 : 0
        let width = max(0, shown - overflowWidth)
        tabsView.frame = NSRect(x: HeaderLayout.padding, y: 4, width: width, height: 28)
        allTabs.isHidden = !overflow
        allTabs.frame = NSRect(x: tabsView.frame.maxX + HeaderLayout.gap, y: 4, width: 26, height: 28)
        let addStart = HeaderLayout.padding + shown + HeaderLayout.gap
        add.frame = NSRect(x: addStart, y: 4, width: HeaderLayout.addWidth, height: 28)
        var group = layout.tabs
        group.size.width = add.frame.maxX + HeaderLayout.padding
        tabGroup.frame = group
        tabGroup.isHidden = layout.tabs.width < 120
        if resized { revealTab() }
    }

    /// Tells each pane how much of it sits under the header and the page controls,
    /// so pages start below the glass but can scroll beneath it.
    func applyInsets() {
        let headerBottom: CGFloat = immersive ? 0 : bar
        let toolsTop = root.bounds.height - 72
        for p in panes where p.superview != nil {
            let f = p.convert(p.bounds, to: root)
            let topInset = max(0, headerBottom - f.minY)
            let bottomInset = immersive ? 0 : max(0, f.maxY - toolsTop)
            p.insets = NSEdgeInsets(top: topInset, left: 0, bottom: bottomInset, right: 0)
        }
    }
}
