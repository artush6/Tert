import AppKit
import XCTest
@testable import Tert

/// In a window on a 1x display, AppKit crops a custom button's symbol to its alignment
/// rectangle. Moving Tert off a Retina screen cut the top and bottom off the toolbar icons.
@MainActor
final class ButtonIconTests: XCTestCase {
    /// AppKit picks the cropping path from the window, so this reproduces it on a Retina Mac too.
    private final class StandardResolutionWindow: NSWindow {
        override var backingScaleFactor: CGFloat { 1 }
    }

    /// The rows of pixels a view draws into, top to bottom, at 1 pixel per point.
    private func inkedRows(_ view: NSView) throws -> [Int] {
        let width = Int(view.bounds.width), height = Int(view.bounds.height)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return (0..<height).filter { row in
            (0..<width).contains { (bitmap.colorAt(x: $0, y: row)?.alphaComponent ?? 0) > 0.15 }
        }
    }

    func testIconsAreNotCroppedOnStandardResolutionDisplays() throws {
        let window = StandardResolutionWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                                              styleMask: [.titled], backing: .buffered, defer: false)
        let content = try XCTUnwrap(window.contentView)
        for symbol in ["magnifyingglass", "square.grid.2x2", "sidebar.left", "rectangle.split.2x1",
                       "arrow.up.left.and.arrow.down.right"] {
            let frame = NSRect(x: 0, y: 0, width: 32, height: 28)
            let button = Button(symbol, symbol)
            button.frame = frame
            // An image view draws the whole symbol, so it shows how tall the icon should be.
            let reference = NSImageView(image: try XCTUnwrap(button.image))
            reference.frame = frame
            content.addSubview(button)
            content.addSubview(reference)

            let drawn = try inkedRows(button), expected = try inkedRows(reference)
            XCTAssertGreaterThan(expected.count, 10, symbol)
            // Cropping loses three rows or more. Antialiasing at the edges can differ by two.
            XCTAssertEqual(Double(drawn.count), Double(expected.count), accuracy: 2, symbol)
        }
    }
}
