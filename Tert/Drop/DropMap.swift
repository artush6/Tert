import Foundation

/// Decides what a drop at a point would do, and which area to highlight for it.
/// Plain geometry in the reader's flipped coordinates, so tests need no window.
struct DropMap {
    /// The visible part of the pages, below the header.
    let area: CGRect
    /// Every pane's frame. They may reach under the header.
    let panes: [CGRect]
    /// Several files, or files while no split is possible, skip the edges.
    let allowsSplitting: Bool
    /// Several files don't fit in one pane, so they open as tabs wherever they land.
    var opensTabs = false

    /// How far each edge's split zone reaches into the page, as a share of its size.
    /// The middle that remains opens a tab, or replaces the document in a split.
    private static let sideReach: CGFloat = 0.28
    private static let endReach: CGFloat = 0.22

    /// Nil outside the pages, such as over the thumbnail sidebar.
    func target(at point: CGPoint) -> (placement: FilePlacement, frame: CGRect)? {
        guard area.contains(point) else { return nil }
        let distances = panes.map { Self.distance(from: point, to: $0) }
        guard !opensTabs, let closest = distances.min(), let side = distances.firstIndex(of: closest) else {
            return (.newTab(), area)
        }
        let pane = panes[side].intersection(area)
        if allowsSplitting, let edge = Self.edge(of: pane, near: point) {
            return (.split(edge, of: side), Self.half(of: pane, at: edge))
        }
        return panes.count == 1 ? (.newTab(), area) : (.replace(side: side), pane)
    }

    /// The tab position a drop at `x` would take, given each tab's frame in the strip.
    static func tabIndex(at x: CGFloat, tabs: [CGRect]) -> Int {
        tabs.filter { $0.midX < x }.count
    }

    /// The edge whose zone holds the point. In a corner, the edge the point is deeper into wins.
    private static func edge(of area: CGRect, near point: CGPoint) -> SplitEdge? {
        let sideZone = area.width * sideReach
        let endZone = area.height * endReach
        guard sideZone > 0, endZone > 0 else { return nil }
        // 0 is on the edge itself and 1 is where its zone ends.
        let depths: [(edge: SplitEdge, depth: CGFloat)] = [
            (.left, (point.x - area.minX) / sideZone),
            (.right, (area.maxX - point.x) / sideZone),
            (.top, (point.y - area.minY) / endZone),
            (.bottom, (area.maxY - point.y) / endZone)
        ]
        guard let nearest = depths.min(by: { $0.depth < $1.depth }), nearest.depth < 1 else { return nil }
        return nearest.edge
    }

    private static func half(of area: CGRect, at edge: SplitEdge) -> CGRect {
        let length = edge.sideBySide ? area.width / 2 : area.height / 2
        let side: CGRectEdge
        switch edge {
        case .left: side = .minXEdge
        case .right: side = .maxXEdge
        case .top: side = .minYEdge
        case .bottom: side = .maxYEdge
        }
        return area.divided(atDistance: length, from: side).slice
    }

    /// Zero inside the frame. A divider belongs to the closer pane.
    private static func distance(from point: CGPoint, to frame: CGRect) -> CGFloat {
        let horizontal = max(frame.minX - point.x, 0, point.x - frame.maxX)
        let vertical = max(frame.minY - point.y, 0, point.y - frame.maxY)
        return hypot(horizontal, vertical)
    }
}
