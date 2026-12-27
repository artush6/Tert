import AppKit

extension Reader {
    /// Window-wide keys and clicks: zoom shortcuts, Escape, hover reveal, choosing a pane.
    func handle(_ event: NSEvent) -> NSEvent? {
        guard let window = root.window, event.window === window else { return event }
        if event.type == .mouseMoved && immersive {
            hover(root.convert(event.locationInWindow, from: nil))
        }
        if event.type == .keyDown, event.modifierFlags.contains(.command),
           ["+", "=", "-", "0"].contains(event.charactersIgnoringModifiers ?? "") {
            switch event.charactersIgnoringModifiers {
            case "0": zoom(0)
            case "-": zoom(-1)
            default: zoom(1)
            }
            return nil
        }
        if event.type == .keyDown, handleMenuKey(event) { return nil }
        if event.type == .rightMouseDown { closeMenu() }
        if event.type == .keyDown, event.keyCode == 53 {
            if tab == nil {
                if library.search.isOpen { library.search.setOpen(false) } else { leaveLibrary() }
                return nil
            }
            if finding { toggleFind(); return nil }
            if focused { toggleFocus(); return nil }
        }
        if event.type == .leftMouseDown {
            if closeMenu(forClickAt: event.locationInWindow) { return nil }
            activatePane(at: event.locationInWindow)
        }
        return event
    }

    /// The floating controls overlap both pages. Follow AppKit's actual click target
    /// so a click on the toolbar, a text field or the divider keeps the active pane.
    func activatePane(at windowPoint: NSPoint) {
        guard tab?.isSplit == true, let parent = root.superview else { return }
        let pointInParent = parent.convert(windowPoint, from: nil)
        guard let target = root.hitTest(pointInParent) else { return }
        if let index = panes.firstIndex(where: { target === $0 || target.isDescendant(of: $0) }) {
            activate(index)
        }
    }
}
