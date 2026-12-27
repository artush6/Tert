import AppKit

/// Opening and closing Tert's menus: under a button, or at the pointer for a right-click.
extension Reader {
    struct OpenMenu {
        enum Anchor {
            case button(Button)
            /// A place in `root`.
            case point(NSPoint)
        }
        let panel: MenuPanel
        let anchor: Anchor
        /// Adds the items. Runs again after a choice that keeps the panel open.
        var fill: (MenuPanel) -> Void

        var button: Button? {
            if case .button(let button) = anchor { return button }
            return nil
        }
    }

    func toggleMenu(under button: Button, width: CGFloat, fill: @escaping (MenuPanel) -> Void) {
        let isOpen = openMenu?.button === button
        closeMenu()
        guard !isOpen else { return }
        open(OpenMenu(panel: MenuPanel(width: width), anchor: .button(button), fill: fill))
    }

    /// Opens a right-click menu. The point is in the window's coordinates.
    func openMenu(at windowPoint: NSPoint, width: CGFloat, fill: @escaping (MenuPanel) -> Void) {
        closeMenu()
        let point = root.convert(windowPoint, from: nil)
        open(OpenMenu(panel: MenuPanel(width: width), anchor: .point(point), fill: fill))
    }

    private func open(_ menu: OpenMenu) {
        openMenu = menu
        menu.button?.selected = true
        menu.panel.dismiss = { [weak self] in self?.closeMenu() }
        menu.fill(menu.panel)
        // Files can still be dropped anywhere, so the drop overlay stays on top.
        root.addSubview(menu.panel, positioned: .below, relativeTo: drop)
        placeMenu()
        menu.panel.appear(from: origin(of: menu))
    }

    /// Shows other items in the same panel, such as the groups a tab can move to.
    func turnMenu(to fill: @escaping (MenuPanel) -> Void) {
        guard let menu = openMenu else { return }
        openMenu?.fill = fill
        Motion.crossfade(menu.panel.content, duration: Motion.hover)
        menu.panel.removeAll()
        fill(menu.panel)
        placeMenu()
        if let field = menu.panel.field { root.window?.makeFirstResponder(field.input) }
    }

    func closeMenu() {
        guard let menu = openMenu else { return }
        let wasEditing = menu.panel.isEditing
        openMenu = nil
        menu.button?.selected = false
        menu.panel.takesClicks = false
        if wasEditing { root.window?.makeFirstResponder(tab == nil ? nil : pdf) }
        menu.panel.disappear(into: origin(of: menu)) { menu.panel.removeFromSuperview() }
    }

    /// Shows the new state after a choice, such as another layout.
    func refillMenu() {
        // Don't take away a name that is being typed.
        guard let menu = openMenu, !menu.panel.isEditing else { return }
        menu.panel.removeAll()
        menu.fill(menu.panel)
        placeMenu()
    }

    // MARK: Place

    func placeMenu() {
        guard let menu = openMenu else { return }
        let margin: CGFloat = 12, gap: CGFloat = 8
        let size = menu.panel.contentSize
        let area = root.bounds.inset(margin, margin)
        // What the panel must not cover. At the pointer that is nothing.
        let source: NSRect
        var left: CGFloat
        switch menu.anchor {
        case .button(let button):
            source = button.convert(button.bounds, to: root).insetBy(dx: 0, dy: -gap)
            // Grow toward the middle of the window.
            left = source.midX < root.bounds.midX ? source.minX : source.maxX - size.width
        case .point(let point):
            source = NSRect(origin: point, size: .zero)
            left = point.x
        }
        left = max(area.minX, min(left, area.maxX - size.width))
        let below = area.maxY - source.maxY, above = source.minY - area.minY
        let opensDown = size.height <= below || below >= above
        let height = min(size.height, max(0, opensDown ? below : above))
        menu.panel.frame = NSRect(x: left.rounded(), y: (opensDown ? source.maxY : source.minY - height).rounded(),
                                  width: size.width, height: height)
    }

    /// The point the panel grows out of, in its own coordinates.
    private func origin(of menu: OpenMenu) -> NSPoint {
        let source: NSPoint
        switch menu.anchor {
        case .button(let button): source = root.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), from: button)
        case .point(let point): source = point
        }
        let frame = menu.panel.frame
        return NSPoint(x: source.x - frame.minX, y: source.y < frame.midY ? 0 : frame.height)
    }

    // MARK: Keys and clicks

    /// Escape, arrows and Return while a menu is open. Returns false for any other key.
    func handleMenuKey(_ event: NSEvent) -> Bool {
        guard let panel = openMenu?.panel else { return false }
        let escape: UInt16 = 53, down: UInt16 = 125, up: UInt16 = 126, returnKey: UInt16 = 36
        if event.keyCode == escape { closeMenu(); return true }
        guard !panel.isEditing else { return false }
        switch event.keyCode {
        case down: panel.moveHighlight(by: 1)
        case up: panel.moveHighlight(by: -1)
        case returnKey: panel.chooseHighlighted()
        default: return false
        }
        return true
    }

    /// A click outside closes the panel. Returns true when the click was meant only for that:
    /// the button that opened the panel would open it again.
    func closeMenu(forClickAt windowPoint: NSPoint) -> Bool {
        guard let menu = openMenu else { return false }
        func contains(_ view: NSView) -> Bool { view.bounds.contains(view.convert(windowPoint, from: nil)) }
        if contains(menu.panel) { return false }
        closeMenu()
        return menu.button.map(contains) ?? false
    }
}
