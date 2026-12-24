import AppKit

/// Holds the panes of the current tab and the draggable lines between them.
/// The tab owns the arrangement. This view shows it and reports changes from dragging.
final class SplitView: Surface {
    /// A divider moved, or a double-click evened out the panes.
    var rearranged: (SplitArrangement) -> Void = { _ in }
    /// The panes have new frames.
    var placed: () -> Void = {}

    private(set) var arrangement = SplitArrangement.pane
    private var panes: [Pane] = []
    private var dividers: [SplitDivider] = []

    /// The views stay in place when only the sizes change.
    func show(_ newPanes: [Pane], arrangement new: SplitArrangement) {
        for pane in panes where !newPanes.contains(pane) { pane.removeFromSuperview() }
        for pane in newPanes where pane.superview !== self { addSubview(pane) }
        panes = newPanes
        arrangement = new

        let wanted = new.count - 1
        while dividers.count > wanted { dividers.removeLast().removeFromSuperview() }
        while dividers.count < wanted { dividers.append(makeDivider()) }
        // The grab area is wider than the line, so it has to sit above the panes.
        for divider in dividers { addSubview(divider) }
        needsLayout = true
    }

    private func makeDivider() -> SplitDivider {
        let view = SplitDivider()
        view.dragged = { [weak self, weak view] point in
            guard let self, let divider = view?.divider else { return }
            let position = divider.sideBySide ? point.x - divider.area.minX : point.y - divider.area.minY
            let length = divider.sideBySide ? divider.area.width : divider.area.height
            let fraction = position / max(1, length - SplitArrangement.dividerWidth)
            let allowed = min(max(fraction, divider.limits.lowerBound), divider.limits.upperBound)
            self.change(to: self.arrangement.settingFraction(allowed, at: divider.path))
        }
        view.evened = { [weak self] in
            guard let self else { return }
            self.change(to: self.arrangement.evened())
        }
        return view
    }

    private func change(to new: SplitArrangement) {
        arrangement = new
        rearranged(new)
        needsLayout = true
    }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let result = arrangement.measure(in: bounds)
        for (pane, frame) in zip(panes, result.panes) { pane.frame = frame }
        for (view, divider) in zip(dividers, result.dividers) { view.show(divider) }
        placed()
    }
}
