import AppKit

/// The app's mark (see `drawEmblem`) in the ink color, for the welcome screen next to the title.
/// Drawn at 80% of the view so the panes sit at the title's cap height instead of its full line.
final class Mark: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let side = min(bounds.width, bounds.height) * 0.8
        let t = NSAffineTransform()
        t.translateX(by: bounds.midX - side / 2, yBy: bounds.midY - side / 2)
        t.scale(by: side / 100)
        t.concat()
        drawEmblem(color: .ink)
    }
}
