import AppKit

/// One window and the reader inside it.
final class ReaderWindow: NSObject, NSWindowDelegate {
    static let defaultSize = NSSize(width: 1080, height: 760)
    // Kept from the app's old name (Leaf) so the saved window frame survives the rename.
    private static let savedFrameName = "Leaf.Reader"

    let reader = Reader()
    let window: NSWindow
    /// The window came to the front.
    var activated: () -> Void = {}
    var closing: () -> Void = {}

    override init() {
        window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.defaultSize),
                          styleMask: [.titled, .resizable, .closable, .miniaturizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        super.init()
        window.delegate = self
        window.acceptsMouseMovedEvents = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        // An empty unified toolbar makes the title bar 52 points tall, so the traffic lights
        // line up with the reader's floating header. The header draws its own controls.
        window.toolbar = NSToolbar(identifier: "Tert.Window")
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 660, height: 460)
        window.title = "Tert"
        window.contentViewController = reader
        window.setContentSize(Self.defaultSize)
        window.center()
    }

    // MARK: The remembered frame

    /// macOS stores one frame under one name, so a single window at a time can own it.
    var remembersFrame: Bool { window.frameAutosaveName == Self.savedFrameName }

    /// Also moves the window to the stored frame, if there is one.
    func rememberFrame() { window.setFrameAutosaveName(Self.savedFrameName) }

    /// Takes over the stored frame from a closing window without moving.
    func takeOverFrame(from other: ReaderWindow) {
        let frame = window.frame
        other.window.setFrameAutosaveName("")
        rememberFrame()
        window.setFrame(frame, display: true)
    }

    // MARK: Window events

    func windowDidBecomeMain(_ notification: Notification) { activated() }
    func windowWillClose(_ notification: Notification) { closing() }

    // A display change can alter the backing scale without resizing the window.
    func windowDidChangeScreen(_ notification: Notification) { reader.root.needsLayout = true }
    func windowDidChangeBackingProperties(_ notification: Notification) { reader.root.needsLayout = true }

    func windowWillEnterFullScreen(_ notification: Notification) { window.toolbar?.isVisible = false }
    func windowDidEnterFullScreen(_ notification: Notification) { setFull(true) }
    func windowDidExitFullScreen(_ notification: Notification) {
        window.toolbar?.isVisible = true
        setFull(false)
    }
    private func setFull(_ full: Bool) {
        reader.full = full
        reader.hovering = false
        reader.sync()
    }
}
