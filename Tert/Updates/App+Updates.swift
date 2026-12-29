import AppKit

extension App {
    /// The command in the Tert menu. It names the new version once there is one, and opens Settings, where the download is.
    @MainActor func addUpdateItem(to menu: NSMenu) {
        let updates = UpdateChecker.shared
        menu.option("") {
            SettingsWindowController.shared.show()
            if updates.newVersion == nil { updates.checkNow() }
        }
        let item = menu.items.last
        func refresh() { item?.title = updates.newVersion.map { "Tert \($0) Is Available…" } ?? "Check for Updates…" }
        refresh()
        NotificationCenter.default.addObserver(forName: UpdateChecker.didChange, object: updates, queue: .main) { _ in
            MainActor.assumeIsolated { refresh() }
        }
    }
}
