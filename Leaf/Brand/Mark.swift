import AppKit

/// The app's emblem drawn in the ink color, for the welcome screen.
final class Mark: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let t = NSAffineTransform()
        t.scaleX(by: bounds.width / 100, yBy: bounds.height / 100)
        t.concat()
        drawEmblem(ink: .ink, fold: .secondaryLabelColor)
    }
}
