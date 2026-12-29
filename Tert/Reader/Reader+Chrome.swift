import AppKit
import PDFKit

/// The controls around the pages: side bar, focus mode, hover reveal, find and zoom.
extension Reader {
    func toggleSidebar() {
        guard tab != nil else { return }
        let show = !isSidebarOpen
        focused = false
        setSidebar(open: show)
        if show {
            prepareSidebar()
            UsageReporter.shared.used(.sidebar)
        }
        sync(animated: true)
    }

    /// Puts a hidden side bar just outside the window, so it can slide in.
    private func prepareSidebar() {
        guard sidebar.isHidden else { return }
        sidebar.frame.origin.x = -sidebar.frame.width
        sidebar.isHidden = false
    }

    /// The window's own buttons leave with the header.
    func showWindowButtons(_ visible: Bool, animated: Bool) {
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = root.window?.standardWindowButton(type) else { continue }
            if animated { button.transition(to: visible ? 1 : 0, duration: Motion.move) } else { button.alphaValue = visible ? 1 : 0 }
        }
    }

    func toggleFocus() {
        guard tab != nil else { return }
        closeMenu()
        focused.toggle()
        changeImmersion()
    }

    /// The header, the side bar and the page tools leave or return together.
    func changeImmersion() {
        hovering = false
        isNearPageControl = false
        isNearPageMarks = false
        if finding {
            isClosingSearch = true
            searchBar.disappear { [weak self] in self?.hideSearch() }
        }
        if isSidebarOpen { prepareSidebar() }
        sync(animated: true)
        showPageTools(duration: Motion.move)
        if tab != nil { root.window?.makeFirstResponder(pdf) }
    }

    private func hideSearch() {
        searchBar.isHidden = true
        searchBar.alphaValue = 1
        isClosingSearch = false
        findButton.selected = false
    }

    /// In focus mode and full screen, the pointer at the top edge brings the header back, and
    /// the page control and marks show when it comes near them.
    func hover(_ point: NSPoint) {
        guard immersive else { return }
        hoverPageTools(point)
        let reveal: CGFloat = full ? 40 : 24
        let near = point.y < (hovering ? reveal + 64 : reveal)
        if near {
            hideTask?.cancel()
            hideTask = nil
            if !hovering { setHover(true) }
        } else if hovering && hideTask == nil {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.hideTask = nil
                if self.immersive && self.openMenu == nil { self.setHover(false) }
            }
            hideTask = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Motion.patience, execute: work)
        }
    }
    func setHover(_ visible: Bool) {
        hovering = visible
        guard !finding else { return }
        animateLayout()
    }

    func toggleFind() {
        guard tab != nil else { return library.search.setOpen(true) }
        if finding {
            isClosingSearch = true
            searchBar.disappear { [weak self] in
                // Opened again before it was gone.
                if self?.isClosingSearch == true { self?.hideSearch() }
            }
            sync()
            root.window?.makeFirstResponder(pdf)
        } else {
            UsageReporter.shared.used(.find)
            isClosingSearch = false
            searchBar.isHidden = false
            sync()
            searchBar.appear()
            search.selectText(nil)
        }
    }
    @objc func submitSearch() { if !search.stringValue.isEmpty { find() } }
    func find(backwards: Bool = false) {
        guard let doc = pdf.document else { return }
        let term = search.stringValue
        if term.isEmpty { if !finding { toggleFind() }; return }
        let options: NSString.CompareOptions = backwards ? [.caseInsensitive, .backwards] : .caseInsensitive
        let last = pdf.currentSelection
        if let result = doc.findString(term, fromSelection: last, withOptions: options)
            ?? (last == nil ? nil : doc.findString(term, fromSelection: nil, withOptions: options)) {
            pdf.setCurrentSelection(result, animate: true)
            pdf.scrollSelectionToVisible(nil)
        } else { NSSound.beep() }
    }

    func zoom(_ direction: Int) {
        guard tab != nil else { return }
        pane.bestFit = direction == 0
        if direction == 0 { pane.fitPage() }
        else if direction > 0 { pdf.zoomIn(nil) }
        else { pdf.zoomOut(nil) }
        refresh()
        pane.showScale()
    }
}
