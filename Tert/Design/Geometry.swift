import Foundation

extension NSRect {
    /// Like `insetBy`, but never returns the null rectangle (whose origin is infinite)
    /// when the rect is smaller than the inset; the size just stops at zero.
    func inset(_ dx: CGFloat, _ dy: CGFloat) -> NSRect {
        NSRect(x: minX + dx, y: minY + dy, width: max(0, width - dx * 2), height: max(0, height - dy * 2))
    }
}
