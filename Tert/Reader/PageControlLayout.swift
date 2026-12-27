import Foundation

/// Where the parts of the page control go, small and open. Both share the right edge, so the
/// control grows to the left out of its corner. Distances are in points.
struct PageControlLayout {
    static let height: CGFloat = 38
    /// Room around the shape, so the pointer opens it a little before it arrives.
    static let margin: CGFloat = 14

    /// Digits in the document's last page number.
    let digits: Int
    let isOpen: Bool

    private let button: CGFloat = 32
    private let scaleWidth: CGFloat = 54
    private var numberWidth: CGFloat { CGFloat(max(2, digits)) * 8.5 + 6 }
    private var totalWidth: CGFloat { CGFloat(max(1, digits)) * 8.5 + 18 }

    struct Frames {
        var shape = CGRect.zero
        var previous = CGRect.zero, number = CGRect.zero, total = CGRect.zero, next = CGRect.zero
        var rule = CGRect.zero
        var minus = CGRect.zero, scale = CGRect.zero, plus = CGRect.zero
    }

    var shapeWidth: CGFloat {
        let texts = numberWidth + totalWidth + scaleWidth
        // Two digits leave some air before a single one, so the small shape needs less padding.
        if !isOpen { return 6 + texts + 9 + 6 }
        return 6 + texts + 4 * button + 17 + 6
    }

    /// The size of the whole view, which stays the same while the shape opens.
    static func size(digits: Int) -> CGSize {
        let open = PageControlLayout(digits: digits, isOpen: true)
        return CGSize(width: open.shapeWidth + 2 * margin, height: height + 2 * margin)
    }

    var frames: Frames {
        let right = Self.size(digits: digits).width - Self.margin
        let top = Self.margin
        var result = Frames()
        result.shape = CGRect(x: right - shapeWidth, y: top, width: shapeWidth, height: Self.height)

        // Lay out from the right edge, which doesn't move.
        var edge = right - 6
        func take(_ width: CGFloat, height: CGFloat = 28) -> CGRect {
            edge -= width
            return CGRect(x: edge, y: top + (Self.height - height) / 2, width: width, height: height)
        }
        // While small, the buttons wait behind the text they will appear beside.
        func hidden(near frame: CGRect) -> CGRect {
            CGRect(x: frame.midX - button / 2, y: top + 5, width: button, height: 28)
        }
        if isOpen {
            result.plus = take(button)
            result.scale = take(scaleWidth)
            result.minus = take(button)
            edge -= 8
            result.rule = take(1, height: 15)
            edge -= 8
            result.next = take(button)
            result.total = take(totalWidth, height: 17)
            result.number = take(numberWidth, height: 17)
            result.previous = take(button)
        } else {
            result.scale = take(scaleWidth)
            edge -= 4
            result.rule = take(1, height: 15)
            edge -= 4
            result.total = take(totalWidth, height: 17)
            result.number = take(numberWidth, height: 17)
            result.plus = hidden(near: result.scale)
            result.minus = hidden(near: result.scale)
            result.next = hidden(near: result.total)
            result.previous = hidden(near: result.number)
        }
        return result
    }
}
