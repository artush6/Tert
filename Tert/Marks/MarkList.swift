import AppKit

/// The marks in `PageMarks`, close together or spread out as a list. An open list that is
/// taller than its frame scrolls and fades at the end where there is more.
final class MarkList: Surface {
    static let rowHeight: CGFloat = 30
    /// Closed, the lines sit nearer to the edge, clear of the page.
    static let closedShift: CGFloat = 12
    private static let fadeHeight: CGFloat = 22

    private(set) var rows: [MarkRow] = []
    private(set) var isOpen = false
    /// How far the open list is scrolled down.
    private(set) var position: CGFloat = 0
    /// Where there is paper behind the list, in this view's coordinates.
    var paper: [NSRect] = [] { didSet { if paper != oldValue { placePaper() } } }
    private let fade = CAGradientLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
    }
    required init?(coder: NSCoder) { fatalError() }

    var openHeight: CGFloat { CGFloat(rows.count) * Self.rowHeight }
    var closedHeight: CGFloat { CGFloat(rows.count) * closedSpacing }
    private var closedSpacing: CGFloat { min(13, min(220, bounds.height) / CGFloat(max(1, rows.count))) }
    private var overflow: CGFloat { max(0, openHeight - bounds.height) }

    func show(_ entries: [ContentsEntry], choose: @escaping (ContentsEntry) -> Void) {
        rows.forEach { $0.removeFromSuperview() }
        rows = entries.map { MarkRow($0) }
        for row in rows {
            row.choose = { [weak row] in if let row { choose(row.entry) } }
            addSubview(row)
        }
        position = 0
    }

    /// Call inside `Motion.run` when `animated`.
    func setOpen(_ open: Bool, animated: Bool) {
        if open, !isOpen { centerCurrent() }
        isOpen = open
        place(animated: animated)
        for row in rows { row.setOpen(open, animated: animated) }
    }

    /// Opens a long list where the reader is.
    private func centerCurrent() {
        let current = rows.firstIndex(where: \.isCurrent) ?? 0
        let middle = (CGFloat(current) + 0.5) * Self.rowHeight
        position = min(overflow, max(0, middle - bounds.height / 2))
    }

    /// Returns whether the list moved.
    func scroll(by distance: CGFloat) -> Bool {
        let target = min(overflow, max(0, position + distance))
        guard isOpen, target != position else { return false }
        position = target
        place(animated: false)
        return true
    }

    /// Worked out from the final layout, so it is right while the rows are still moving.
    func row(at point: NSPoint) -> MarkRow? {
        guard isOpen, bounds.contains(point), point.x < bounds.width - Self.closedShift else { return nil }
        let index = Int((point.y + position) / Self.rowHeight)
        return rows.indices.contains(index) ? rows[index] : nil
    }

    /// The middle of an open row in this view.
    func middle(of row: MarkRow) -> CGFloat {
        (CGFloat(rows.firstIndex(of: row) ?? 0) + 0.5) * Self.rowHeight - position
    }

    override func layout() {
        super.layout()
        position = min(overflow, position)
        place(animated: false)
    }

    private func place(animated: Bool) {
        for (index, row) in rows.enumerated() {
            let frame = isOpen ? rowFrame(x: 0, middle: middle(of: row)) : closedFrame(index)
            (animated ? row.animator() : row).frame = frame
        }
        placePaper()
        fadeEnds()
    }

    private func closedFrame(_ index: Int) -> NSRect {
        let first = (bounds.height - closedHeight + closedSpacing) / 2
        return rowFrame(x: Self.closedShift, middle: first + CGFloat(index) * closedSpacing)
    }

    private func rowFrame(x: CGFloat, middle: CGFloat) -> NSRect {
        NSRect(x: x, y: (middle - Self.rowHeight / 2).rounded(),
               width: bounds.width - Self.closedShift, height: Self.rowHeight)
    }

    /// Tells each row where it lies on paper. Always for its closed place, because only closed
    /// rows show it and a row's own frame lags behind while the list closes.
    private func placePaper() {
        for (index, row) in rows.enumerated() {
            let frame = closedFrame(index)
            row.paper = paper.map { $0.intersection(frame) }.filter { !$0.isEmpty }
                .map { $0.offsetBy(dx: -frame.minX, dy: -frame.minY) }
        }
    }

    /// Only an end with rows beyond it fades.
    private func fadeEnds() {
        let above = position > 1, below = overflow - position > 1
        guard isOpen, above || below, bounds.height > 2 * Self.fadeHeight else { layer?.mask = nil; return }
        let share = Double(Self.fadeHeight / bounds.height)
        let shown = CGColor(gray: 0, alpha: 1), gone = CGColor(gray: 0, alpha: 0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fade.frame = bounds
        fade.locations = [0, NSNumber(value: share), NSNumber(value: 1 - share), 1]
        fade.colors = [above ? gone : shown, shown, shown, below ? gone : shown]
        layer?.mask = fade
        CATransaction.commit()
    }
}
