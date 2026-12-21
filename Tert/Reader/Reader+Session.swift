import AppKit

/// Saves the open tabs when Tert quits and reopens them at the next launch
/// (Settings → Reopen tabs from last time). Stored in UserDefaults under `session`:
/// file paths, page numbers and layouts per side, plus the split shape and selected tab.
extension Reader {
    private static let sessionKey = "session"

    func saveSession() {
        save()
        let entries: [[String: Any]] = tabs.map { t in
            ["paths": t.views.map { $0.book.url.path },
             "pages": t.views.map { $0.index },
             "styles": t.views.map { $0.style.rawValue },
             "active": t.active, "sideBySide": t.sideBySide, "fraction": Double(t.fraction)]
        }
        let selected = tab.flatMap { t in tabs.firstIndex { $0 === t } } ?? -1
        UserDefaults.standard.set(["tabs": entries, "selected": selected], forKey: Self.sessionKey)
    }

    /// Loads last session's files off the main thread, rebuilds their tabs, then calls `done`.
    /// Files that moved, vanished or need a password are skipped.
    func restoreSession(then done: @escaping () -> Void) {
        guard Preferences.restoreTabs,
              let session = UserDefaults.standard.dictionary(forKey: Self.sessionKey),
              let entries = session["tabs"] as? [[String: Any]], !entries.isEmpty else { done(); return }
        let selected = session["selected"] as? Int ?? -1
        busy += 1
        spinner.startAnimation(nil)
        Importer.queue.async {
            var loaded: [String: Book] = [:]
            let books: [[Book]] = entries.map { entry in
                (entry["paths"] as? [String] ?? []).compactMap { path in
                    if let book = loaded[path] { return book }
                    guard FileManager.default.fileExists(atPath: path),
                          let book = try? Importer.load(URL(fileURLWithPath: path)), !book.pdf.isLocked else { return nil }
                    loaded[path] = book
                    return book
                }
            }
            DispatchQueue.main.async {
                self.busy -= 1
                if self.busy == 0 { self.spinner.stopAnimation(nil) }
                var chosen: Tab?
                for (i, entry) in entries.enumerated() {
                    let sides = books[i]
                    guard let first = sides.first else { continue }
                    let t = Tab(first)
                    let pages = entry["pages"] as? [Int] ?? []
                    let styles = entry["styles"] as? [String] ?? []
                    t.views = sides.enumerated().map { n, book in
                        Position(book: book, style: styles.indices.contains(n) ? ReadingLayout(rawValue: styles[n]) ?? .vertical : .vertical,
                                 index: pages.indices.contains(n) ? pages[n] : 0)
                    }
                    t.active = min(max(0, entry["active"] as? Int ?? 0), t.views.count - 1)
                    t.sideBySide = entry["sideBySide"] as? Bool ?? true
                    t.fraction = CGFloat(entry["fraction"] as? Double ?? 0.5)
                    self.tabs.append(t)
                    if i == selected { chosen = t }
                }
                if let t = chosen ?? self.tabs.last { self.select(t) }
                done()
            }
        }
    }
}
