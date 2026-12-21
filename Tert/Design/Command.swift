import AppKit

/// A menu item that runs a closure. Build menus with `NSMenu.option`.
final class Command: NSMenuItem {
    var invoke: () -> Void = {}
    init(_ title: String, key: String = "", flags: NSEvent.ModifierFlags = .command,
         checked: Bool = false, symbol: String? = nil, action: @escaping () -> Void) {
        super.init(title: title, action: #selector(run), keyEquivalent: key)
        invoke = action
        target = self
        keyEquivalentModifierMask = flags
        state = checked ? .on : .off
        if let symbol { image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func run() { invoke() }
}

extension NSMenu {
    func option(_ title: String, _ key: String = "", _ flags: NSEvent.ModifierFlags = .command,
                checked: Bool = false, symbol: String? = nil, action: @escaping () -> Void) {
        addItem(Command(title, key: key, flags: flags, checked: checked, symbol: symbol, action: action))
    }
    /// Opens the menu just below `view`, aligned with its leading edge.
    func show(_ view: NSView) {
        popUp(positioning: nil, at: NSPoint(x: 0, y: view.isFlipped ? view.bounds.height + 6 : -6), in: view)
    }
}
