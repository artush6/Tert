import AppKit

/// Every user setting, stored in UserDefaults. Setting a value posts `didChange`,
/// which the reader and the Settings window listen to so changes apply at once.
enum Preferences {
    static let didChange = Notification.Name("Tert.PreferencesDidChange")
    private static var store: UserDefaults { .standard }
    private static func changed() { NotificationCenter.default.post(name: didChange, object: nil) }

    /// Space between pages in the reader, in points. Key `pageGap`.
    static var pageGap: CGFloat {
        get { CGFloat(store.object(forKey: "pageGap") as? Double ?? 24) }
        set { store.set(Double(newValue), forKey: "pageGap"); changed() }
    }
    /// Space between thumbnails in the side bar, in points. Key `previewGap`.
    static var previewGap: CGFloat {
        get { CGFloat(store.object(forKey: "previewGap") as? Double ?? 14) }
        set { store.set(Double(newValue), forKey: "previewGap"); changed() }
    }
    /// The layout new tabs open in. Key `defaultLayout`.
    static var defaultLayout: ReadingLayout {
        get { store.string(forKey: "defaultLayout").flatMap(ReadingLayout.init) ?? .vertical }
        set { store.set(newValue.rawValue, forKey: "defaultLayout"); changed() }
    }
    /// Light, dark or following the system. Key `appearance`. Light (the white theme) by default.
    static var appearance: AppearanceChoice {
        get { store.string(forKey: "appearance").flatMap(AppearanceChoice.init) ?? .light }
        set { store.set(newValue.rawValue, forKey: "appearance"); newValue.apply(); changed() }
    }
    /// Reopen last session's tabs at launch. Key `restoreTabs`.
    static var restoreTabs: Bool {
        get { store.object(forKey: "restoreTabs") as? Bool ?? true }
        set { store.set(newValue, forKey: "restoreTabs"); changed() }
    }
    /// Look for a new version once a day. Key `checkForUpdates`.
    static var checkForUpdates: Bool {
        get { store.object(forKey: "checkForUpdates") as? Bool ?? true }
        set { store.set(newValue, forKey: "checkForUpdates"); changed() }
    }
    /// Share anonymous usage and crash reports. Kept by `UsageReporter`, which also forgets the anonymous ID when it's off.
    @MainActor static var sharesUsage: Bool {
        get { UsageReporter.shared.isOn }
        set { UsageReporter.shared.setSharing(newValue); changed() }
    }
    /// Compact or wide tab bar. Key `tabBarStyle`.
    static var tabBarStyle: TabBarStyle {
        get { store.string(forKey: "tabBarStyle").flatMap(TabBarStyle.init) ?? .compact }
        set { store.set(newValue.rawValue, forKey: "tabBarStyle"); changed() }
    }

    /// Show the side bar in new windows, as it was left last time. Key `sidebarOpen`.
    /// Doesn't post `didChange`: every window opens and closes its own.
    static var sidebarOpen: Bool {
        get { store.object(forKey: "sidebarOpen") as? Bool ?? true }
        set { store.set(newValue, forKey: "sidebarOpen") }
    }

    static let pageGaps: [(String, CGFloat)] = [("Narrow", 8), ("Regular", 24), ("Wide", 48)]
    static let previewGaps: [(String, CGFloat)] = [("Compact", 4), ("Regular", 14), ("Spacious", 28)]
}

/// The app's appearance setting.
enum AppearanceChoice: String, CaseIterable {
    case system, light, dark
    var title: String { rawValue.capitalized }
    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}
