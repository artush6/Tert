import AppKit

/// Build the header and the find field once. Reader+Layout positions their containers.
extension Reader {
    func setUpHeader() {
        header.scrollTarget = { [weak self] point in
            guard let self else { return nil }
            let p = self.header.convert(point, to: self.root)
            return self.panes.first { $0.superview != nil && $0.convert($0.bounds, to: self.root).contains(p) }?.view
        }
        [showPages, libraryControl].forEach { navGroup.addSubview($0) }
        showPages.isQuiet = true
        tabPill.radius = HeaderLayout.controlHeight / 2
        tabPill.fill = .tabFill
        tabPill.border = .selectedEdge
        tabLine.addSubview(tabPill)
        tabsView.addSubview(tabLine)
        [tabsView, add, allTabs].forEach { tabGroup.addSubview($0) }
        for button in [mode, divide, findButton, focus] {
            button.isQuiet = true
            viewGroup.addSubview(button)
        }
        [navGroup, tabGroup, viewGroup, updateButton].forEach { header.addSubview($0) }
        updateButton.isQuiet = true
        updateButton.invoke = { SettingsWindowController.shared.show() }
        showUpdate()
        home.invoke = { [weak self] in
            guard let self else { return }
            if self.tab == nil { self.leaveLibrary() } else { self.showLibrary() }
        }
        groupButton.invoke = { [weak self] in
            guard let self else { return }
            self.toggleMenu(under: self.groupButton, width: 236) { [weak self] in self?.fillGroupMenu($0) }
        }
        showPages.invoke = { [weak self] in self?.toggleSidebar() }
        allTabs.isQuiet = true
        allTabs.setIcon("chevron.down", size: 10, weight: .medium)
        allTabs.invoke = { [weak self] in
            guard let self else { return }
            self.toggleMenu(under: self.allTabs, width: 300) { [weak self] panel in
                guard let self else { return }
                for item in self.tabs {
                    panel.addRow(item.title, isSelected: item === self.tab) { [weak self] in self?.select(item) }
                }
            }
        }
        add.isQuiet = true
        add.setIcon("plus", size: 13, weight: .medium)
        add.context = { [weak self] point in
            self?.openMenu(at: point, width: 220) { [weak self] panel in
                panel.addRow("Open…", symbol: "folder", note: "⌘O") { self?.choose() }
                panel.addRow("Open in Split…", symbol: "rectangle.split.2x1", note: "⇧⌘O",
                             isEnabled: self?.tab?.canSplit == true) { self?.choose(placement: .split(.right)) }
            }
        }
        add.invoke = { [weak self] in self?.choose() }
        findButton.invoke = { [weak self] in self?.toggleFind() }
        mode.invoke = { [weak self] in
            guard let self else { return }
            self.toggleMenu(under: self.mode, width: 300) { [weak self] in self?.fillLayoutMenu($0) }
        }
        divide.invoke = { [weak self] in
            guard let self else { return }
            self.toggleMenu(under: self.divide, width: 276) { [weak self] in self?.fillSplitMenu($0) }
        }
        focus.invoke = { [weak self] in self?.toggleFocus() }
    }

    @objc func showUpdate() {
        let name = UpdateChecker.shared.newVersion.map { "Tert \($0) is available" } ?? ""
        updateButton.toolTip = name
        updateButton.setAccessibilityLabel(name)
        root.needsLayout = true
    }

    func setUpFind() {
        searchBar.isHidden = true
        search.placeholderString = "Find in document"
        search.target = self
        search.action = #selector(submitSearch)
        search.focusRingType = .none
        // The bar around it is the field's shape.
        search.isBezeled = false
        search.font = .systemFont(ofSize: 13)
        search.textColor = .ink
        search.usesSingleLineMode = true
        search.cell?.isScrollable = true
        search.setAccessibilityLabel("Find in document")
        search.drawsBackground = false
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
}
