/// The features counted while sharing is on (see `UsageReporter`). The names are what PostHog shows, so renaming
/// one starts its count again. They never say which document.
enum UsageFeature: String, CaseIterable {
    case openFile = "open_file"
    case split, sidebar, find, library
    case tabGroup = "tab_group"
    case newWindow = "new_window"
}
