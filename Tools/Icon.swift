import AppKit

// Renders the app icon's two layer images from drawEmblem (Tert/Brand/Emblem.swift):
//   Panes.png       ink panes for the white (default) icon
//   Panes-Dark.png  paper panes for the dark icon appearance
// TertIcon.icon/icon.json picks the image and the background fill per appearance.
// Run from the repository root:
//   cat Tert/Brand/Emblem.swift Tools/Icon.swift > /tmp/icon.swift && swift /tmp/icon.swift

let ink = NSColor(srgbRed: 0x16 / 255.0, green: 0x16 / 255.0, blue: 0x17 / 255.0, alpha: 1)
let paper = NSColor(srgbRed: 0xF3 / 255.0, green: 0xF1 / 255.0, blue: 0xEC / 255.0, alpha: 1)

func render(_ name: String, color: NSColor) throws {
    let canvas: CGFloat = 1024, size = canvas * 0.56
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.clear(CGRect(x: 0, y: 0, width: canvas, height: canvas))
    ctx.translateBy(x: (canvas - size) / 2, y: (canvas - size) / 2)
    ctx.scaleBy(x: size / 100, y: size / 100)
    drawEmblem(color: color)
    NSGraphicsContext.restoreGraphicsState()
    try image.representation(using: .png, properties: [:])!.write(to:
        URL(fileURLWithPath: "Tert/Resources/TertIcon.icon/Assets/\(name).png"))
}

try render("Panes", color: ink)
try render("Panes-Dark", color: paper)
