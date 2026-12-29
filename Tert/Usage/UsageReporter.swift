import Foundation

/// Tells the people who make Tert which features are used and where it crashed. Off until the person agrees,
/// and it never sends anything they read or write.
///
/// Each feature is reported at most once a day, so the numbers say how many copies used it, not how often.
@MainActor
final class UsageReporter {
    static let shared = UsageReporter()

    /// PostHog's address and the shared project's key. The key is public: it can only send, never read.
    static let address = URL(string: "https://eu.i.posthog.com/i/v0/e/")!
    static let projectKey = "phc_uvgZNjAqJ2JqQQNRDiovqXyECt29xJ94yDT9dJpw8EUp"

    /// Sends one event and says whether it arrived.
    typealias Send = @MainActor ([String: Any]) async -> Bool

    private(set) var isOn: Bool
    /// True on the second launch, if the person hasn't been asked yet.
    private(set) var shouldAsk = false

    private enum Keys {
        static let isOn = "sharesUsage"
        static let launchedBefore = "launchedBefore"
        static let anonymousID = "usageID"
        static let lastSent = "usageLastSent"
        static let crashesSentUntil = "crashesSentUntil"
    }
    private let defaults: UserDefaults
    private let bundleID: String
    private let crashFolder: URL
    private let send: Send
    /// On their way, so using a feature twice in a row doesn't send it twice.
    private var sending: Set<String> = []

    /// Goes up with every answer, so work that started under an earlier answer can tell and stop.
    private var answer = 0

    init(defaults: UserDefaults = .standard, bundleID: String = Bundle.main.bundleIdentifier ?? "",
         crashFolder: URL = URL.libraryDirectory.appending(path: "Logs/DiagnosticReports"),
         send: @escaping Send = UsageReporter.post) {
        self.defaults = defaults
        self.bundleID = bundleID
        self.crashFolder = crashFolder
        self.send = send
        isOn = defaults.bool(forKey: Keys.isOn)
    }

    /// Tests run inside the app and share its settings, so they must neither ask nor send.
    private static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// Called once at launch.
    func start() {
        guard !Self.isTesting else { return }
        shouldAsk = defaults.object(forKey: Keys.isOn) == nil && defaults.bool(forKey: Keys.launchedBefore)
        defaults.set(true, forKey: Keys.launchedBefore)
        guard isOn else { return }
        sendOnceToday("app_used")
        Task {
            // Leave launch alone; look a little later.
            try? await Task.sleep(for: .seconds(5))
            await sendNewCrashes()
        }
    }

    /// The person's answer, from the question or from Settings. Off forgets the anonymous ID as well.
    func setSharing(_ share: Bool) {
        shouldAsk = false
        answer += 1
        sending = []
        defaults.set(share, forKey: Keys.isOn)
        if share {
            // Only what happens from now on: they hadn't agreed to share earlier crashes.
            defaults.set(Date(), forKey: Keys.crashesSentUntil)
        } else {
            for key in [Keys.anonymousID, Keys.lastSent, Keys.crashesSentUntil] { defaults.removeObject(forKey: key) }
        }
        isOn = share
        if share { sendOnceToday("app_used") }
    }

    func used(_ feature: UsageFeature) {
        sendOnceToday("app_used")
        sendOnceToday("feature_used", feature: feature)
    }

    private func sendOnceToday(_ event: String, feature: UsageFeature? = nil) {
        let name = feature?.rawValue ?? event
        let now = Date()
        let today = now.formatted(.iso8601.year().month().day())
        let answer = answer
        guard agrees(since: answer), lastSent[name] != today, sending.insert(name).inserted else { return }
        let event = self.event(event, feature.map { ["feature": $0.rawValue] } ?? [:], at: now)
        Task {
            // Turned off before it left: don't send it. Turned off on its way: remember nothing.
            guard agrees(since: answer) else { return }
            let arrived = await send(event)
            guard agrees(since: answer) else { return }
            sending.remove(name)
            if arrived { lastSent[name] = today }
        }
    }

    /// True while the person still shares and hasn't changed their answer since. The saved answer counts too,
    /// because it may have been changed in another open copy of the app.
    private func agrees(since earlier: Int) -> Bool {
        isOn && answer == earlier && defaults.bool(forKey: Keys.isOn)
    }

    /// macOS writes a crash down when it happens; Tert finds it the next time it opens.
    func sendNewCrashes() async {
        let answer = answer
        guard agrees(since: answer), let since = defaults.object(forKey: Keys.crashesSentUntil) as? Date else { return }
        let (bundleID, folder) = (bundleID, crashFolder)
        let crashes = await Task.detached(priority: .utility) { CrashReport.all(after: since, bundleID: bundleID, in: folder) }.value
        // An app that crashes over and over shouldn't send every one of them.
        for crash in crashes.suffix(5) {
            guard agrees(since: answer), await send(event("$exception", crash.properties, at: crash.date)),
                  agrees(since: answer) else { return }
            defaults.set(crash.date, forKey: Keys.crashesSentUntil)
        }
    }

    private var lastSent: [String: String] {
        get { defaults.dictionary(forKey: Keys.lastSent) as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: Keys.lastSent) }
    }

    /// A random number for this copy of the app, made when it's first needed. It says nothing about the person.
    private var anonymousID: String {
        if let saved = defaults.string(forKey: Keys.anonymousID) { return saved }
        let new = UUID().uuidString
        defaults.set(new, forKey: Keys.anonymousID)
        return new
    }

    /// Everything that is sent, in one place.
    private func event(_ name: String, _ properties: [String: Any], at date: Date) -> [String: Any] {
        let system = ProcessInfo.processInfo.operatingSystemVersion
        var all: [String: Any] = [
            "app": "tert", "source": "mac",
            "app_version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?",
            "macos_version": "\(system.majorVersion).\(system.minorVersion)",
            // No profile of a person, and no guess at where they are.
            "$process_person_profile": false, "$geoip_disable": true,
        ]
        all.merge(properties) { _, new in new }
        return ["api_key": Self.projectKey, "event": name, "distinct_id": anonymousID,
                "timestamp": date.formatted(.iso8601), "properties": all]
    }

    private static func post(_ event: [String: Any]) async -> Bool {
        guard !isTesting, let body = try? JSONSerialization.data(withJSONObject: event) else { return false }
        var request = URLRequest(url: address, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Ephemeral: no cookies and nothing left on disk.
        let answer = try? await URLSession(configuration: .ephemeral).data(for: request)
        return (answer?.1 as? HTTPURLResponse)?.statusCode == 200
    }
}
