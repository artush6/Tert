import Foundation

/// Where the covers go: in rows from the left, each in its true proportions, all of a row
/// standing on the same line with room for the title below.
struct CoverLayout {
    /// A stretch of covers with an optional heading, such as one folder.
    struct Group { var hasHeading = false; var aspects: [CGFloat] }
    struct Result {
        var headings: [CGRect] = []
        /// One rectangle per cover, group after group, without its title.
        var covers: [CGRect] = []
        var height: CGFloat = 0
    }

    let width: CGFloat
    let coverHeight: CGFloat
    static let titleHeight: CGFloat = 46
    private let columnGap: CGFloat = 36
    private let rowGap: CGFloat = 34
    private let headingHeight: CGFloat = 38
    /// Narrower covers would leave no room for their title.
    private let narrowest: CGFloat = 104

    /// Upright pages share one height. Wide ones cover about the same area instead, so slides
    /// don't tower over books.
    func size(aspect: CGFloat) -> CGSize {
        let upright: CGFloat = 0.78
        guard aspect > upright else { return CGSize(width: (coverHeight * max(0.3, aspect)).rounded(), height: coverHeight) }
        let area = coverHeight * coverHeight * upright
        let width = min((area * aspect).squareRoot(), coverHeight * 1.6)
        return CGSize(width: width.rounded(), height: (width / aspect).rounded())
    }

    func place(_ groups: [Group]) -> Result {
        var result = Result()
        var top: CGFloat = 0
        for group in groups {
            if group.hasHeading {
                result.headings.append(CGRect(x: 0, y: top, width: width, height: headingHeight))
                top += headingHeight
            }
            var left: CGFloat = 0
            for aspect in group.aspects {
                let size = size(aspect: aspect)
                let column = max(narrowest, size.width)
                if left > 0, left + column > width {
                    left = 0
                    top += coverHeight + Self.titleHeight + rowGap
                }
                result.covers.append(CGRect(x: left, y: top + coverHeight - size.height, width: size.width, height: size.height))
                left += column + columnGap
            }
            if !group.aspects.isEmpty { top += coverHeight + Self.titleHeight + rowGap }
        }
        result.height = top
        return result
    }
}
