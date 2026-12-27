import AppKit

/// The app's mark (see `drawEmblem`) as the library button's icon.
enum Mark {
    /// It takes the button's color like an SF Symbol.
    static func icon(height: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: height * 0.94, height: height), flipped: false) { bounds in
            let t = NSAffineTransform()
            t.scaleX(by: bounds.width / 100, yBy: bounds.height / 100)
            t.concat()
            drawEmblem(color: .black)
            return true
        }
        image.isTemplate = true
        return image
    }
}
