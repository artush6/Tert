import AppKit

/// Every frame in the reader is set here, in flipped coordinates (top-left origin).
/// `place()` runs on each layout pass; `animateLayout()` runs it inside an animation
/// so the sidebar, header and page controls slide instead of jumping.
extension Reader {
    private var bar: CGFloat { Self.barHeight }
    /// Space between the glass groups and the window's edges.
    private var margin: CGFloat { 16 }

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
        let w = root.bounds.width, h = root.bounds.height
        guard w > 0, h > 0 else { return }
        welcome.frame = root.bounds
        welcome.leading = leadingInset
        // In full screen the system menu bar slides down over the top 32 points.
        let top: CGFloat = full && immersive ? 32 : 0
        let barY = hiddenBars ? -bar - 12 : top
        set(header, NSRect(x: 0, y: barY, width: w, height: bar), alpha: hiddenBars ? 0 : 1)
        set(fade, NSRect(x: 0, y: barY, width: w, height: bar + 6), alpha: hiddenBars ? 0 : 1)
        placeHeader(width: w)

        let findWidth: CGFloat = 330
        searchBar.frame = NSRect(x: w - margin - findWidth, y: top + bar + 6, width: findWidth, height: 40)
        search.frame = NSRect(x: 8, y: 6, width: 210, height: 28)
        for (i, b) in [searchPrev, searchNext, done].enumerated() {
            b.frame = NSRect(x: 226 + CGFloat(i) * 32, y: 6, width: 28, height: 28)
        }

        let showSidebar = thumbnails && !focused && tab != nil
        let sideWidth = max(124, min(previewWidth, w - 405))
        let sideY = top + bar
        let sideFrame = NSRect(x: 10, y: sideY + 4, width: sideWidth, height: max(1, h - sideY - 14))
        set(sidebar, showSidebar ? sideFrame : sideFrame.offsetBy(dx: -sideWidth - 16, dy: 0), alpha: showSidebar ? 1 : 0)
        let left: CGFloat = showSidebar ? sideFrame.maxX + 6 : 0
        set(split, NSRect(x: left, y: 0, width: max(1, w - left), height: h))

        let toolsWidth: CGFloat = 328, toolsHeight: CGFloat = 44
        set(tools, NSRect(x: ((left + w - toolsWidth) / 2).rounded(), y: hiddenBars ? h + 12 : h - toolsHeight - 20,
                          width: toolsWidth, height: toolsHeight), alpha: hiddenBars ? 0 : 1)
        prev.frame = NSRect(x: 8, y: 8, width: 30, height: 28)
        number.frame = NSRect(x: 41, y: 14, width: 38, height: 17)
        total.frame = NSRect(x: 83, y: 14, width: 44, height: 17)
        next.frame = NSRect(x: 128, y: 8, width: 30, height: 28)
        rule.frame = NSRect(x: 166, y: 14, width: 1, height: 16)
        minus.frame = NSRect(x: 175, y: 8, width: 30, height: 28)
        scale.frame = NSRect(x: 207, y: 8, width: 78, height: 28)
        plus.frame = NSRect(x: 289, y: 8, width: 30, height: 28)
        spinner.frame = NSRect(x: w - 30, y: h - 30, width: 16, height: 16)
        if !animating { applyInsets() }
    }

    /// The three glass groups: navigation on the left, tabs next to it, view options on the right.
    private func placeHeader(width w: CGFloat) {
        let y: CGFloat = 8, height: CGFloat = 36
        navGroup.frame = NSRect(x: leadingInset, y: y, width: 6 + 2 * 32 + 6, height: height)
        showPages.frame = NSRect(x: 6, y: 4, width: 32, height: 28)
        home.frame = NSRect(x: 38, y: 4, width: 32, height: 28)

        let viewWidth: CGFloat = 6 + 4 * 32 + 6
        viewGroup.frame = NSRect(x: w - margin - viewWidth, y: y, width: viewWidth, height: height)
        for (i, b) in [findButton, mode, divide, focus].enumerated() {
            b.frame = NSRect(x: 6 + CGFloat(i) * 32, y: 4, width: 32, height: 28)
        }

        let tabX = navGroup.frame.maxX + 10
        let room = max(0, viewGroup.frame.minX - 10 - tabX)
        let strip = stripRoom
        let wide = Preferences.tabBarStyle == .wide
        let overflow = tabLine.frame.width > strip + 0.5
        let shown = wide ? strip : min(tabLine.frame.width, strip)
        tabsView.frame = NSRect(x: 6, y: 4, width: max(0, overflow ? strip - 28 : shown), height: 28)
        allTabs.isHidden = !overflow
        allTabs.frame = NSRect(x: tabsView.frame.maxX + 2, y: 4, width: 26, height: 28)
        if wide {
            // The group fills the space between the side groups, like Safari's tab bar.
            add.frame = NSRect(x: room - 6 - 30, y: 4, width: 30, height: 28)
            tabGroup.frame = NSRect(x: tabX, y: y, width: room, height: height)
        } else {
            // The group hugs the tabs, with + right after the last one.
            add.frame = NSRect(x: (overflow ? allTabs.frame.maxX : tabsView.frame.maxX + 2), y: 4, width: 30, height: 28)
            tabGroup.frame = NSRect(x: tabX, y: y, width: add.frame.maxX + 6, height: height)
        }
        tabGroup.isHidden = room < 120
        // Wide tabs share the strip's width, so rebuild them when the window changes size.
        if wide && abs(strip - builtStripRoom) > 0.5 && !tabs.isEmpty {
            builtStripRoom = strip
            DispatchQueue.main.async { [weak self] in self?.updateTabs() }
        }
    }

    /// The width the tabs may use: the space between the side groups, minus the
    /// tab group's padding and its + button.
    var stripRoom: CGFloat {
        let w = root.bounds.width
        let tabX = leadingInset + 76 + 10
        let room = w - margin - (6 + 4 * 32 + 6) - 10 - tabX
        return max(0, room - 6 - 2 - 30 - 6)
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
