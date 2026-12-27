import Foundation

/// How the tab group in the header is sized. Chosen in Settings, stored by `Preferences`.
enum TabBarStyle: String, CaseIterable {
    /// Each tab is as wide as its title.
    case compact
    /// The tabs share all the room between the buttons on both sides.
    case wide

    var title: String { self == .compact ? "Compact" : "Wide" }
    var detail: String { self == .compact ? "Tabs fit their titles" : "Tabs fill the bar" }
}
