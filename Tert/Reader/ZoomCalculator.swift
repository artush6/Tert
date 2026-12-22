import Foundation

/// Distances are in points. A scale of 1 displays a PDF at 100%.
struct ZoomCalculator {
    static let minimum: CGFloat = 0.01
    static let maximum: CGFloat = 12

    let viewport: CGSize
    let page: CGSize
    let columns: CGFloat

    /// A page must fit both ways. Reserve a point per edge for PDFKit rounding.
    /// The floating bottom bar can overlap the page, so only subtract the header.
    func fitPage(header: CGFloat, gap: CGFloat) -> CGFloat {
        let edgeAllowance: CGFloat = 2
        let availableWidth = viewport.width - columns * gap - edgeAllowance
        let availableHeight = viewport.height - header - gap - edgeAllowance

        // PDFKit may report an empty page box while a document loads.
        let spreadWidth = max(1, page.width) * columns
        let pageHeight = max(1, page.height)
        let horizontalScale = availableWidth / spreadWidth
        let verticalScale = availableHeight / pageHeight
        return limited(min(horizontalScale, verticalScale))
    }

    /// Keep the existing fit-width margins independent of the vertical page spacing.
    func fitWidth() -> CGFloat {
        let sideMargin: CGFloat = 14
        let spine: CGFloat = columns == 2 ? 20 : 0
        let spreadWidth = page.width * columns + spine
        let availableWidth = viewport.width - 2 * sideMargin
        return limited(availableWidth / max(1, spreadWidth))
    }

    private func limited(_ scale: CGFloat) -> CGFloat {
        if scale < Self.minimum { return Self.minimum }
        if scale > Self.maximum { return Self.maximum }
        return scale
    }
}
