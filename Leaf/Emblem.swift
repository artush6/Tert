import AppKit

// The leaf's tip doubles as a folded corner. The cut between the two blades is its vein.
func drawEmblem(ink: NSColor, fold: NSColor) {
    ink.setFill()
    let leaf = NSBezierPath()
    leaf.move(to: NSPoint(x: 12, y: 9))
    leaf.curve(to: NSPoint(x: 62, y: 92), controlPoint1: NSPoint(x: 5, y: 63), controlPoint2: NSPoint(x: 25, y: 91))
    leaf.line(to: NSPoint(x: 62, y: 73))
    leaf.curve(to: NSPoint(x: 73, y: 62), controlPoint1: NSPoint(x: 62, y: 65), controlPoint2: NSPoint(x: 65, y: 62))
    leaf.line(to: NSPoint(x: 91, y: 62))
    leaf.curve(to: NSPoint(x: 27, y: 9), controlPoint1: NSPoint(x: 88, y: 26), controlPoint2: NSPoint(x: 61, y: 6))
    leaf.curve(to: NSPoint(x: 61, y: 57), controlPoint1: NSPoint(x: 30, y: 27), controlPoint2: NSPoint(x: 46, y: 47))
    leaf.curve(to: NSPoint(x: 12, y: 9), controlPoint1: NSPoint(x: 39, y: 48), controlPoint2: NSPoint(x: 26, y: 33))
    leaf.close()
    leaf.fill()
    fold.setFill()
    let corner = NSBezierPath()
    corner.move(to: NSPoint(x: 68, y: 91))
    corner.line(to: NSPoint(x: 91, y: 68))
    corner.line(to: NSPoint(x: 74, y: 68))
    corner.curve(to: NSPoint(x: 68, y: 74), controlPoint1: NSPoint(x: 70, y: 68), controlPoint2: NSPoint(x: 68, y: 70))
    corner.close()
    corner.fill()
}
