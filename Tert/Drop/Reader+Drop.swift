import AppKit

/// Connects the drop overlay to the reader: which target is under the pointer, what a drop
/// does, the marker between tabs, and revealing the hidden header in focus mode and full screen.
extension Reader {
    func setUpDrop() {
        dropMarker.fill = .ink
        dropMarker.radius = 1
        dropMarker.isHidden = true
        tabLine.addSubview(dropMarker)
        drop.target = { [weak self] point, payload in
            // Mouse-moved events stop during a drag, so reveal the hidden header from here.
            self?.hover(point)
            return self?.dropTarget(at: point, payload: payload)
        }
        drop.targeted = { [weak self] target in self?.showDropMarker(for: target) }
        drop.dropped = { [weak self] payload, placement in
            switch payload {
            case .files(let urls): self?.open(urls, placement: placement)
            case .pane(let side): self?.placePane(side, placement)
            case .tab(let id): self?.placeTab(id, placement)
            }
        }
    }

    /// A pane dropped on another's edge moves there, in its middle swaps, and on the tabs
    /// becomes a tab of its own.
    private func placePane(_ side: Int, _ placement: FilePlacement) {
        switch placement {
        case .split(let edge, let target): if let target { movePane(side, to: edge, of: target) }
        case .replace(let other): swapPanes(side, other)
        case .newTab(let index): detachPane(side, at: index)
        }
    }

    func dropTarget(at point: NSPoint, payload: DropPayload) -> DropTarget? {
        guard let tab else { return welcomeTarget(for: payload) }
        if !hiddenBars, !tabGroup.isHidden, point.y < header.frame.maxY {
            return tabStripTarget(at: point)
        }

        let headerBottom = immersive ? 0 : header.frame.maxY
        let pages = split.frame
        let area = NSRect(x: pages.minX, y: headerBottom, width: pages.width, height: pages.maxY - headerBottom)
        let frames = visiblePanes.map { $0.convert($0.bounds, to: root) }
        let map = DropMap(area: area, panes: frames, allowsSplitting: canSplit(tab, with: payload),
                          opensTabs: payload.fileCount > 1)
        // Beside the pages, over the thumbnails, a drop opens a tab.
        let result = map.target(at: point) ?? (.newTab(), area)
        guard isUseful(result.placement, for: payload, in: tab) else { return nil }
        return target(result.placement, frame: result.frame, in: tab, payload: payload)
    }

    private func canSplit(_ tab: Tab, with payload: DropPayload) -> Bool {
        switch payload {
        case .files: return tab.canSplit
        // Moving a pane doesn't add one, so it works in a full tab too.
        case .pane: return true
        case .tab(let id):
            guard let dragged = findTab(id)?.tab else { return false }
            // A tab dropped on its own page adds one more view of it.
            let added = dragged === tab ? 1 : dragged.views.count
            return tab.views.count + added <= SplitArrangement.maximumPanes
        }
    }

    /// False where a drop would change nothing, or would have to close something.
    private func isUseful(_ placement: FilePlacement, for payload: DropPayload, in tab: Tab) -> Bool {
        switch (payload, placement) {
        case (.files, _): return true
        case (.pane(let moved), .split(_, let side)): return side != moved
        case (.pane(let moved), .replace(let side)): return side != moved
        // On the tab strip a pane becomes a tab. The strip is handled before this.
        case (.pane, .newTab): return false
        case (.tab, .split): return true
        case (.tab(let id), .replace):
            guard let dragged = findTab(id)?.tab else { return false }
            return dragged !== tab && !dragged.isSplit
        // Within its own window the tab is already there.
        case (.tab(let id), .newTab): return findTab(id).map { $0.owner !== self } ?? false
        }
    }

    private func target(_ placement: FilePlacement, frame: NSRect, in tab: Tab, payload: DropPayload) -> DropTarget {
        DropTarget(placement: placement, frame: frame.inset(8, 8), radius: 16,
                   hint: hint(for: placement, in: tab, payload: payload))
    }

    private func welcomeTarget(for payload: DropPayload) -> DropTarget? {
        if case .pane = payload { return nil }
        // The empty welcome screen already has a drop area with its own text.
        if !welcome.empty.isHidden {
            let zone = welcome.empty.convert(welcome.empty.bounds, to: root)
            return DropTarget(placement: .newTab(), frame: zone.inset(-6, -6), radius: 28, hint: nil)
        }
        let title: String
        switch payload.fileCount {
        case 0: title = "Move Tab Here"
        case 1: title = "Open"
        default: title = "Open \(payload.fileCount) Files"
        }
        return DropTarget(placement: .newTab(), frame: root.bounds.inset(10, 10), radius: 16,
                          hint: .init(title: title, symbol: "arrow.down.doc"))
    }

    private func tabStripTarget(at point: NSPoint) -> DropTarget {
        let index = DropMap.tabIndex(at: tabLine.convert(point, from: root).x, tabs: tabFrames)
        let strip = tabGroup.convert(tabGroup.bounds, to: root)
        return DropTarget(placement: .newTab(at: index), frame: strip, radius: strip.height / 2, hint: nil)
    }

    private func hint(for placement: FilePlacement, in tab: Tab, payload: DropPayload) -> DropTarget.Hint {
        var isPane = false
        if case .pane = payload { isPane = true }
        switch placement {
        case .newTab:
            if case .tab = payload { return .init(title: "Move Tab Here", symbol: "plus.square.on.square") }
            let count = payload.fileCount
            let title = count == 1 ? "Open in New Tab" : "Open \(count) Files in Tabs"
            return .init(title: title, symbol: "plus.square.on.square")
        case .split(let edge, _):
            let verb = isPane ? "Move" : "Split"
            switch edge {
            case .left: return .init(title: "\(verb) Left", symbol: "rectangle.lefthalf.filled")
            case .right: return .init(title: "\(verb) Right", symbol: "rectangle.righthalf.filled")
            case .top: return .init(title: "\(verb) Above", symbol: "rectangle.tophalf.filled")
            case .bottom: return .init(title: "\(verb) Below", symbol: "rectangle.bottomhalf.filled")
            }
        case .replace(let side):
            let name = tab.views[side].book.name
            // Files take the document's place. Panes and tabs trade places with it.
            return payload.fileCount == 0 ? .init(title: "Swap with “\(name)”", symbol: "arrow.left.arrow.right")
                : .init(title: "Replace “\(name)”", symbol: "arrow.triangle.2.circlepath")
        }
    }

    /// Glides the marker to the gap where the new tab would go.
    private func showDropMarker(for target: DropTarget?) {
        let frames = tabFrames
        guard let target, target.hint == nil, case .newTab(let position?) = target.placement, !frames.isEmpty else {
            dropMarker.isHidden = true
            // Let the header hide again once the drag has left it.
            if target == nil { hover(NSPoint(x: root.bounds.midX, y: root.bounds.midY)) }
            return
        }
        let width: CGFloat = 2
        let left: CGFloat
        if position == 0 {
            left = frames[0].minX
        } else if position >= frames.count {
            left = frames[frames.count - 1].maxX - width
        } else {
            left = (frames[position - 1].maxX + frames[position].minX - width) / 2
        }
        let frame = NSRect(x: left.rounded(), y: 5, width: width, height: 18)
        slide(dropMarker, to: frame, animated: true)
        // Bring the neighboring tabs into view when the strip overflows.
        tabsView.reveal(frame.insetBy(dx: -40, dy: 0))
    }
}
