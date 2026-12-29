import AppKit

// The picture behind the icons in Tert's disk image: white, thin lines, the app's grays.
// Tools/release.sh runs it together with Tert/Brand/Emblem.swift. The two icon positions must match that script.

let size = NSSize(width: 640, height: 420)
let iconCenters = [NSPoint(x: 176, y: 214), NSPoint(x: 464, y: 214)]
let ink = NSColor(srgbRed: 0x16 / 255.0, green: 0x16 / 255.0, blue: 0x17 / 255.0, alpha: 1)
let quiet = NSColor(white: 0.45, alpha: 1)

func write(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, centerX: CGFloat, y: CGFloat) {
    let text = NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .kern: -size * 0.02])
    text.draw(at: NSPoint(x: centerX - text.size().width / 2, y: y))
}

func draw(scale: CGFloat, to url: URL) throws {
    let picture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    picture.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
    NSColor.white.setFill()
    NSRect(origin: .zero, size: size).fill()

    // Finder measures from the top, AppKit from the bottom.
    let center = size.width / 2
    let emblem: CGFloat = 26
    NSGraphicsContext.saveGraphicsState()
    let place = NSAffineTransform()
    place.translateX(by: center - emblem / 2, yBy: size.height - 40 - emblem)
    place.scale(by: emblem / 100)
    place.concat()
    drawEmblem(color: ink)
    NSGraphicsContext.restoreGraphicsState()
    write("Drag Tert into Applications", size: 20, weight: .medium, color: ink, centerX: center, y: size.height - 104)

    let line = NSBezierPath()
    let y = size.height - iconCenters[0].y
    line.move(to: NSPoint(x: center - 34, y: y))
    line.line(to: NSPoint(x: center + 34, y: y))
    line.move(to: NSPoint(x: center + 24, y: y + 10))
    line.line(to: NSPoint(x: center + 34, y: y))
    line.line(to: NSPoint(x: center + 24, y: y - 10))
    line.lineWidth = 2
    line.lineCapStyle = .round
    line.lineJoinStyle = .round
    NSColor(white: 0.7, alpha: 1).setStroke()
    line.stroke()

    write("Free and open source. macOS 14 or later.", size: 12, weight: .regular, color: quiet, centerX: center, y: 34)
    NSGraphicsContext.restoreGraphicsState()
    try picture.representation(using: .png, properties: [:])!.write(to: url)
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try draw(scale: 1, to: folder.appendingPathComponent("background.png"))
try draw(scale: 2, to: folder.appendingPathComponent("background@2x.png"))
