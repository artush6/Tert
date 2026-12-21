import AppKit
import PDFKit

/// The controls around the pages: thumbnails, focus mode, hover reveal, find and zoom.
extension Reader {
    func toggleThumbs() {
        guard tab != nil else { return }
        let show = focused || !thumbnails
        thumbnails = show
        focused = false
        if show {
            sidebarClosing = false
            if sidebar.isHidden {
                sidebar.isHidden = false
                sidebar.alphaValue = 0
                sidebar.frame.origin.x = -sidebar.frame.width - 16
            }
            sync(animated: true)
        } else {
            sidebarClosing = true
            sync(animated: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + Motion.standard) { [weak self] in
                guard let self, self.sidebarClosing else { return }
                self.sidebarClosing = false
                self.sidebar.isHidden = !self.thumbnails || self.focused || self.tab == nil
                self.attachSidebar()
            }
        }
    }

    func toggleFocus() {
        guard tab != nil else { return }
        focused.toggle()
        hovering = false
        searchBar.isHidden = true
        sync(animated: true)
        root.window?.makeFirstResponder(pdf)
    }

    /// In focus mode and full screen, the pointer near the top or bottom edge reveals the controls.
    func hover(_ point: NSPoint) {
        guard immersive else { return }
        let reveal: CGFloat = full ? 40 : 24
        let near = point.y < (hovering ? reveal + 64 : reveal) ||
            point.y > root.bounds.height - (hovering ? 80 : 36)
        if near {
            hideTask?.cancel()
            hideTask = nil
            if !hovering { setHover(true) }
        } else if hovering && hideTask == nil {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.hideTask = nil
                if self.immersive && self.number.currentEditor() == nil { self.setHover(false) }
            }
            hideTask = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
        }
    }
    func setHover(_ visible: Bool) {
        hovering = visible
        guard !finding else { return }
        animateLayout()
    }

    func toggleFind() {
        guard tab != nil else { return }
        searchBar.isHidden.toggle()
        sync()
        if finding {
            searchBar.appear(scale: 0.96, duration: Motion.quick)
            search.selectText(nil)
        } else {
            root.window?.makeFirstResponder(pdf)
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
