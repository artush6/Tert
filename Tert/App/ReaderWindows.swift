import AppKit

/// Every open window. Opens and closes them, moves tabs out into new ones and saves them all.
final class ReaderWindows {
    private(set) var all: [ReaderWindow] = []
    private weak var lastActive: ReaderWindow?

    /// The window that menus and files from Finder act on.
    var current: ReaderWindow? { all.first { $0 === lastActive } ?? all.first }

    /// Creates a window without showing it, so its content can be set first.
    @discardableResult
    func add(frame: NSRect? = nil) -> ReaderWindow {
        let added = ReaderWindow()
        added.reader.windows = self
        added.activated = { [weak self, weak added] in self?.lastActive = added }
        added.closing = { [weak self, weak added] in
            if let added { self?.remove(added) }
        }
        if let frame { added.window.setFrame(frame, display: false) }
        all.append(added)
        return added
    }

    func openEmpty() {
        let frame = current.map { cascade(from: $0) }
        add(frame: frame).window.makeKeyAndOrderFront(nil)
    }

    /// Closing a window closes its ordinary tabs. Named groups move to a window that stays.
    /// The last window is kept, because quitting still has to save its tabs.
    private func remove(_ closed: ReaderWindow) {
        guard all.count > 1 else { return }
        all.removeAll { $0 === closed }
        guard let heir = current else { return }
        closed.reader.save()
        heir.reader.adopt(closed.reader.namedGroups)
        closed.reader.namedGroups = []
        if closed.remembersFrame { heir.takeOverFrame(from: closed) }
    }

    /// A window whose last tab moved elsewhere has nothing left to show.
    func closeIfEmpty(_ reader: Reader) {
        // Wait for the drag that emptied it to end.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.all.count > 1, reader.isEmpty else { return }
            self.all.first { $0.reader === reader }?.window.close()
        }
    }

    // MARK: Moving a tab out

    /// Gives a tab its own window under the pointer, or beside its old window without a point.
    func detach(_ tab: Tab, from reader: Reader, at point: NSPoint? = nil) {
        guard let source = all.first(where: { $0.reader === reader }) else { return }
        let size = reader.full ? ReaderWindow.defaultSize : source.window.frame.size
        let frame = point.map { Self.frame(size: size, under: $0) } ?? cascade(from: source)
        if reader.holdsOnly(tab) {
            // A new window would be the same as this one, so move it.
            if point != nil, !reader.full { source.window.setFrame(frame, display: true, animate: !Motion.reduced) }
            return
        }
        reader.close(tab)
        let new = add(frame: frame)
        new.reader.insert(tab)
        new.window.makeKeyAndOrderFront(nil)
    }

    /// Puts the tab strip under the pointer and keeps the window on that screen.
    private static func frame(size: NSSize, under point: NSPoint) -> NSRect {
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? NSRect(origin: .zero, size: size)
        let fitted = NSSize(width: min(size.width, area.width), height: min(size.height, area.height))
        let distanceToTabs: CGFloat = 240
        let left = min(max(area.minX, point.x - distanceToTabs), area.maxX - fitted.width)
        let bottom = min(max(area.minY, point.y + Reader.barHeight / 2 - fitted.height), area.maxY - fitted.height)
        return NSRect(origin: NSPoint(x: left, y: bottom), size: fitted)
    }

    private func cascade(from source: ReaderWindow) -> NSRect {
        let step: CGFloat = 28
        return source.window.frame.offsetBy(dx: step, dy: -step)
    }

    // MARK: Session

    /// The first window keeps the original top-level keys, so older versions can still read
    /// them. The other windows are in their own list.
    func saveSession(to defaults: UserDefaults = .standard) {
        let filled = all.filter { !$0.reader.isEmpty }
        guard let first = filled.first ?? all.first else { return }
        var session = first.reader.sessionRecord()
        session["windows"] = filled.dropFirst().map { item in
            var record = item.reader.sessionRecord()
            record["frame"] = item.window.frameDescriptor
            return record
        }
        defaults.set(session, forKey: "session")
    }

    /// Restores into the first window and opens the others behind it.
    func restoreSession(from defaults: UserDefaults = .standard, reopen: Bool = Preferences.restoreTabs,
                        then done: @escaping () -> Void) {
        guard let first = all.first, let session = defaults.dictionary(forKey: "session") else {
            done()
            return
        }
        let loads = DispatchGroup()
        loads.enter()
        first.reader.restoreSession(session, reopen: reopen) { loads.leave() }
        for record in session["windows"] as? [[String: Any]] ?? [] {
            guard reopen else {
                // Named groups stay available even when tabs don't reopen.
                first.reader.adopt(TabGroup.named(in: record))
                continue
            }
            let other = add()
            if let frame = record["frame"] as? String { other.window.setFrame(from: frame) }
            other.window.order(.below, relativeTo: first.window.windowNumber)
            loads.enter()
            other.reader.restoreSession(record, reopen: true) { loads.leave() }
        }
        loads.notify(queue: .main, execute: done)
    }
}
