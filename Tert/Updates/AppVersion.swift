import Foundation

/// A dotted version such as 1.4.0, compared number by number: 1.10 is newer than 1.9, and 1.4 equals 1.4.0.
struct AppVersion: Comparable {
    private let numbers: [Int]

    /// Nil for text that isn't a version, such as an unfilled `$(MARKETING_VERSION)`.
    init?(_ text: String) {
        guard text.first?.isNumber == true else { return nil }
        var numbers = text.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
        while numbers.last == 0 { numbers.removeLast() }
        self.numbers = numbers
    }

    static func < (first: AppVersion, second: AppVersion) -> Bool {
        first.numbers.lexicographicallyPrecedes(second.numbers)
    }

    /// The version text in an app's Info.plist.
    static func text(fromPlist data: Data) -> String? {
        let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        let text = (plist?["CFBundleShortVersionString"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.flatMap { AppVersion($0) == nil ? nil : $0 }
    }
}
