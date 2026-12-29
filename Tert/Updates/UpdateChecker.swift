import AppKit

/// Learns about new versions by reading the version number on the repository's main branch.
/// It never downloads or installs anything by itself. A new version is offered, and the person
/// downloads the disk image and drags it into Applications, like the first time.
@MainActor
final class UpdateChecker {
    static let shared = UpdateChecker()
    static let didChange = Notification.Name("Tert.UpdatesDidChange")

    /// XcodeGen writes this file from project.yml. Pushing a higher version to main announces it.
    static let manifestURL = URL(string: "https://raw.githubusercontent.com/artush6/Tert/main/Tert/Resources/Info.plist")!
    /// Tools/release.sh uploads the disk image under this name for every release.
    static let downloadURL = URL(string: "https://github.com/artush6/Tert/releases/latest/download/Tert.dmg")!
    static let notesURL = URL(string: "https://github.com/artush6/Tert/releases/latest")!

    enum Status { case idle, checking, upToDate, failed }
    typealias Fetch = (URLRequest) async throws -> (Data, URLResponse)

    private(set) var status = Status.idle { didSet { changed() } }
    /// A version newer than this copy. Kept when a later check fails, so the offer doesn't disappear.
    private(set) var newVersion: String?
    /// The download was handed to the browser. What is left is quitting and replacing the app.
    private(set) var downloadStarted = false { didSet { changed() } }
    private(set) var lastChecked: Date?
    let currentVersion: String

    private static let day: TimeInterval = 24 * 60 * 60
    private let store: UserDefaults
    private let fetch: Fetch
    private var timer: Timer?

    init(store: UserDefaults = .standard,
         currentVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
         fetch: @escaping Fetch = { try await URLSession(configuration: .ephemeral).data(for: $0) }) {
        self.store = store
        self.currentVersion = currentVersion
        self.fetch = fetch
        lastChecked = store.object(forKey: "lastUpdateCheck") as? Date
        // Offers a version found before the last quit without asking again.
        offer(store.string(forKey: "latestVersion"))
    }

    /// Called once at launch. Looks at most once a day, and only while the setting is on.
    func start() {
        // Tests run inside the app and share its settings.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let hourly = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIfDue() }
        }
        hourly.tolerance = 10 * 60
        timer = hourly
        // Leaves the launch to the documents.
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in self?.checkIfDue() }
    }

    func checkIfDue() {
        guard Preferences.checkForUpdates, isDue() else { return }
        checkNow()
    }

    func isDue(at now: Date = Date()) -> Bool {
        guard let lastChecked else { return true }
        return now.timeIntervalSince(lastChecked) >= Self.day
    }

    func checkNow() { Task { await check() } }

    func check() async {
        guard status != .checking else { return }
        status = .checking
        var request = URLRequest(url: Self.manifestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("Tert/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await fetch(request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let latest = AppVersion.text(fromPlist: data) else {
            status = .failed
            return
        }
        lastChecked = Date()
        store.set(lastChecked, forKey: "lastUpdateCheck")
        store.set(latest, forKey: "latestVersion")
        offer(latest)
        status = .upToDate
    }

    func download() {
        NSWorkspace.shared.open(Self.downloadURL)
        downloadStarted = true
    }

    func openNotes() { NSWorkspace.shared.open(Self.notesURL) }

    private func offer(_ latest: String?) {
        guard let latest, let found = AppVersion(latest), let current = AppVersion(currentVersion) else { return }
        newVersion = found > current ? latest : nil
    }

    private func changed() { NotificationCenter.default.post(name: Self.didChange, object: self) }
}
