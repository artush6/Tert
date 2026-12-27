import AppKit

extension Reader {
    /// Applies Settings changes to what's on screen: tab bar style, page and thumbnail spacing.
    func applyPreferences() {
        for p in panes {
            p.setGap(Preferences.pageGap)
            if p.bestFit { p.fitPage() }
        }
        sidebar.previews.applyGap()
        updateTabs()
        refillMenu()
    }
}
