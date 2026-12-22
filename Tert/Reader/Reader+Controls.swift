import AppKit

/// Build the floating controls once. Reader+Layout positions their containers.
extension Reader {
    /// Only the glass group moves during a resize. Its controls keep fixed, equal hit areas.
    private func installButtons(_ buttons: [Button], in group: Glass) {
        for (index, button) in buttons.enumerated() {
            button.frame = HeaderLayout.buttonFrame(at: index)
            group.content.addSubview(button)
        }
    }

    func setUpHeader() {
        header.scrollTarget = { [weak self] point in
            guard let self else { return nil }
            let p = self.header.convert(point, to: self.root)
            return self.panes.first { $0.superview != nil && $0.convert($0.bounds, to: self.root).contains(p) }?.view
        }
        installButtons([showPages, groupButton, home], in: navGroup)
        tabPill.radius = 14
        tabPill.fill = .selectedFill
        paneMarker.radius = 1
        paneMarker.fill = .ink
        tabLine.addSubview(tabPill)
        tabLine.addSubview(paneMarker)
        tabsView.addSubview(tabLine)
        [tabsView, add, allTabs].forEach { tabGroup.content.addSubview($0) }
        installButtons([findButton, mode, divide, focus], in: viewGroup)
        [navGroup, tabGroup, viewGroup].forEach { header.addSubview($0) }
        home.invoke = { [weak self] in self?.select(nil) }
        showPages.invoke = { [weak self] in self?.toggleThumbs() }
        allTabs.setIcon("chevron.down", size: 11, weight: .medium)
        allTabs.invoke = { [weak self] in
            guard let self else { return }
            let list = NSMenu()
            for item in self.tabs {
                list.option(item.name, checked: item === self.tab) { [weak self] in self?.select(item) }
            }
            list.show(self.allTabs)
        }
        add.setIcon("plus", size: 13, weight: .medium)
        add.context = { [weak self] in
            let m = NSMenu()
            m.option("Recent Files", symbol: "square.grid.2x2") { [weak self] in self?.select(nil) }
            m.option("Open…", symbol: "folder") { [weak self] in self?.choose() }
            m.option("Open in Split…", symbol: "rectangle.split.2x1") { [weak self] in self?.choose(beside: true) }
            return m
        }
        add.invoke = { [weak self] in self?.choose() }
        findButton.invoke = { [weak self] in self?.toggleFind() }
        mode.invoke = { [weak self] in self?.modeMenu() }
        divide.invoke = { [weak self] in self?.toggleSplit() }
        divide.context = { [weak self] in self?.splitMenu() ?? NSMenu() }
        focus.invoke = { [weak self] in self?.toggleFocus() }
    }

    func setUpTools() {
        placeToolButtons()
        rule.fill = .separatorColor
        number.isBezeled = false
        number.drawsBackground = false
        number.alignment = .right
        number.focusRingType = .none
        number.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        number.textColor = .ink
        number.setAccessibilityLabel("Page number")
        number.delegate = self
        number.target = self
        number.action = #selector(jump)
        total.alignment = .left
        total.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
        scale.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        scale.cornerRadius = 14
        for b in [prev, next] { b.setIcon(b === prev ? "chevron.left" : "chevron.right", size: 13, weight: .semibold) }
        for b in [minus, plus] { b.setIcon(b === minus ? "minus" : "plus", size: 13, weight: .medium) }
        [prev, number, total, next, rule, minus, scale, plus].forEach { tools.content.addSubview($0) }
        prev.invoke = { [weak self] in self?.pdf.goToPreviousPage(nil) }
        next.invoke = { [weak self] in self?.pdf.goToNextPage(nil) }
        minus.invoke = { [weak self] in self?.zoom(-1) }
        plus.invoke = { [weak self] in self?.zoom(1) }
        scale.invoke = { [weak self] in self?.scaleMenu() }
    }

    func setUpFind() {
        searchBar.isHidden = true
        search.placeholderString = "Find in document"
        search.target = self
        search.action = #selector(submitSearch)
        search.sendsWholeSearchString = true
        search.focusRingType = .none
        for b in [searchNext, searchPrev] { b.setIcon(b === searchNext ? "chevron.down" : "chevron.up", size: 12, weight: .semibold) }
        done.setIcon("xmark", size: 11, weight: .semibold)
        [search, searchPrev, searchNext, done].forEach { searchBar.content.addSubview($0) }
        done.invoke = { [weak self] in self?.toggleFind() }
        searchNext.invoke = { [weak self] in self?.find() }
        searchPrev.invoke = { [weak self] in self?.find(backwards: true) }
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        place()
    }

    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat,
                   ofSubviewAt dividerIndex: Int) -> CGFloat { splitView.isVertical ? 185 : 135 }
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat,
                   ofSubviewAt dividerIndex: Int) -> CGFloat {
        (splitView.isVertical ? splitView.bounds.width - 185 : splitView.bounds.height - 135)
    }
    func splitViewDidResizeSubviews(_ notification: Notification) { applyInsets() }

    func updateSplitButton() {
        let isSplit = tab?.views.count == 2
        divide.selected = isSplit
        let symbol: String
        if !isSplit {
            symbol = "rectangle.split.2x1"
        } else if tab?.sideBySide == true {
            symbol = "rectangle.split.2x1.fill"
        } else {
            symbol = "rectangle.split.1x2.fill"
        }
        guard splitSymbol != symbol else { return }
        splitSymbol = symbol
        divide.setIcon(symbol, fallback: "rectangle.split.2x1")
    }
}
