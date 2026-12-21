import Foundation

/// How the tab group in the header is sized. Chosen in Settings, stored by `Preferences`.
enum TabBarStyle: String, CaseIterable {
    /// The glass group hugs the tabs; each tab is as wide as its title.
    case compact
    /// The glass group fills the header between the side groups and tabs share its width.
    case wide

    var title: String { self == .compact ? "Compact" : "Wide" }
    var detail: String { self == .compact ? "Tabs fit their titles" : "Tabs fill the bar" }
}
