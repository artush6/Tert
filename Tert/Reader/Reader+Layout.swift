import AppKit

/// Every frame in the reader is set here, in flipped coordinates (top-left origin).
/// `place()` runs on each layout pass; `animateLayout()` runs it inside an animation
/// so the side bar, header and page control slide instead of jumping.
extension Reader {
    private var bar: CGFloat { Self.barHeight }
    /// Space between the controls and the window's edges.
    private var margin: CGFloat { HeaderLayout.margin }

    func animateLayout(_ completion: (() -> Void)? = nil) {
        animating = true
        slides += 1
        Motion.run(Motion.move, { place() }, completion: { [weak self] in
            self?.slides -= 1
            self?.finishSidebar()
            self?.applyInsets()
            completion?()
        })
        animating = false
        applyInsets()
    }

    /// Sets a frame directly, or through the animator while `animateLayout()` runs.
    func set(_ view: NSView, _ frame: NSRect, alpha: CGFloat? = nil) {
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
        guard !focused, !full, let zoom = root.window?.standardWindowButton(.zoomButton) else { return margin }
        return zoom.convert(zoom.bounds, to: root).maxX + 14
    }

    func place() {
        let size = root.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        drop.frame = root.bounds

        // Leave room for the system menu when the full-screen controls appear.
        let top: CGFloat = full && immersive ? 32 : 0
        let headerTop = hiddenBars ? -bar - 12 : top
        let opacity: CGFloat = hiddenBars ? 0 : 1
        let frame = NSRect(x: 0, y: headerTop, width: size.width, height: bar)
        set(header, frame, alpha: opacity)
        // Starts at the window's edge, so no page shows between it and a lowered header.
        let fadeFrame = NSRect(x: 0, y: headerTop - top, width: size.width, height: top + bar + EdgeFade.reach)
        set(fade, fadeFrame, alpha: opacity)
        Motion.withoutAnimation { placeHeader() }
        let libraryTop = top + bar
        library.frame = NSRect(x: 0, y: libraryTop, width: size.width, height: max(0, size.height - libraryTop))
        placeSearch(right: size.width - margin, top: top + bar + 6)

        let left = placeSidebar(in: size, below: hiddenBars ? 8 : top + bar)
        let pages = NSRect(x: left, y: 0, width: max(1, size.width - left), height: size.height)
        set(split, pages)
        placePageTools(in: pages, below: immersive ? 0 : bar)
        spinner.frame = NSRect(x: left + 16, y: size.height - 32, width: 16, height: 16)
        placeMenu()
        if !animating { applyInsets() }
    }

    private func placeSearch(right: CGFloat, top: CGFloat) {
        let width: CGFloat = 330
        searchBar.frame = NSRect(x: right - width, y: top, width: width, height: 40)
        search.frame = NSRect(x: 16, y: 11, width: 200, height: 17)
        for (index, button) in [searchPrev, searchNext, done].enumerated() {
            button.frame = NSRect(x: 226 + CGFloat(index) * 32, y: 6, width: 28, height: 28)
        }
    }

    /// Below this width the side bar leaves too little room for the pages, so it stays closed
    /// unless it is opened by hand.
    private var isNarrow: Bool { root.bounds.width < 800 }
    var isSidebarOpen: Bool { wantsSidebar && !focused && tab != nil && (!isNarrow || openedWhileNarrow) }

    func setSidebar(open: Bool) {
        wantsSidebar = open
        openedWhileNarrow = open && isNarrow
        Preferences.sidebarOpen = open
    }

    /// Return the left edge of the pages after reserving a visible side bar.
    private func placeSidebar(in size: NSSize, below headerBottom: CGFloat) -> CGFloat {
        if !isNarrow { openedWhileNarrow = false }
        let visible = isSidebarOpen
        let minimumReaderSpace: CGFloat = 405
        let width = max(Sidebar.minimumWidth, min(sidebarWidth, size.width - minimumReaderSpace))
        let shown = NSRect(x: 0, y: headerBottom, width: width, height: max(1, size.height - headerBottom))
        set(sidebar, visible ? shown : shown.offsetBy(dx: -width, dy: 0))
        // While it slides out it has to stay visible. `finishSidebar()` hides it.
        if animating, !visible, !sidebar.isHidden { sidebarClosing = true }
        if visible { sidebarClosing = false }
        // Resizing the window can open or close it, so this can't wait for `sync()`.
        if !sidebarClosing, sidebar.isHidden == visible {
            sidebar.isHidden = !visible
            showPages.selected = visible
            attachSidebar()
            followPages()
        }
        return visible ? width : 0
    }

    private func finishSidebar() {
        guard sidebarClosing, !isSliding else { return }
        sidebarClosing = false
        sidebar.isHidden = !isSidebarOpen
        attachSidebar()
    }

    var headerLayout: HeaderLayout {
        HeaderLayout(width: root.bounds.width, leadingInset: leadingInset, libraryWidth: libraryControl.preferredWidth,
                     showsUpdate: UpdateChecker.shared.newVersion != nil,
                     backingScale: root.window?.backingScaleFactor ?? 1)
    }

    private func placeHeader() {
        let layout = headerLayout
        navGroup.frame = layout.navigation
        viewGroup.frame = layout.actions
        for (button, frame) in zip([mode, divide, findButton, focus], layout.actionButtons) { button.frame = frame }
        showPages.frame = layout.sideBarButton
        libraryControl.frame = layout.libraryControl
        updateButton.isHidden = layout.update == nil
        if let frame = layout.update { updateButton.frame = frame }

        let room = layout.stripRoom
        let resized = room != builtStripRoom
        if resized { layoutTabItems(in: room, animated: false) }

        let overflow = tabLine.frame.width > room
        let wide = Preferences.tabBarStyle == .wide
        let shown = wide ? room : min(room, tabLine.frame.width)
        let controlHeight = HeaderLayout.controlHeight
        let overflowWidth: CGFloat = overflow ? 28 : 0
        tabsView.frame = NSRect(x: 0, y: 0, width: max(0, shown - overflowWidth), height: controlHeight)
        allTabs.isHidden = !overflow
        allTabs.frame = NSRect(x: tabsView.frame.maxX + HeaderLayout.gap, y: 0, width: 26, height: controlHeight)
        add.frame = NSRect(x: shown + HeaderLayout.gap, y: 0, width: HeaderLayout.iconWidth, height: controlHeight)
        var group = layout.tabs
        group.size.width = add.frame.maxX
        tabGroup.frame = group
        tabGroup.isHidden = layout.tabs.width < 120
        if resized { revealTab() }
    }

    /// Tells each pane how much of it sits under the header and the page control,
    /// so pages start below the header but can scroll beneath it.
    func applyInsets() {
        let headerBottom: CGFloat = immersive ? 0 : bar
        // The page control moves to whichever pane is active. Every pane keeps room for it,
        // so clicking another one doesn't shift its pages.
        let controlRoom: CGFloat = immersive ? 0 : 60
        for p in panes where p.superview != nil {
            let f = p.convert(p.bounds, to: root)
            let topInset = max(0, headerBottom - f.minY)
            p.insets = NSEdgeInsets(top: topInset, left: 0, bottom: controlRoom, right: 0)
        }
    }
}
