import AppKit

let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
let ctx = NSGraphicsContext.current!.cgContext
ctx.clear(CGRect(x:0,y:0,width:1024,height:1024))
ctx.translateBy(x: 108, y: 120)
ctx.scaleBy(x: 7.84,y: 7.84)
drawEmblem(ink: .white, fold: NSColor(white: 0.79,alpha: 1))
NSGraphicsContext.restoreGraphicsState()
try image.representation(using: .png, properties: [:])!.write(to:
    URL(fileURLWithPath:"Leaf/Resources/LeafIcon.icon/Assets/Leaf.png"))
