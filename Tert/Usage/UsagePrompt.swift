import AppKit

/// Asks once whether Tert may share anonymous usage and crash reports. Nothing is sent before the answer.
@MainActor
enum UsagePrompt {
    static func askIfNeeded() {
        let usage = UsageReporter.shared
        guard usage.shouldAsk else { return }
        let alert = NSAlert()
        alert.messageText = "Help improve Tert?"
        alert.informativeText = """
        Tert can send anonymous reports: which features you use on which day, your versions of Tert and macOS, \
        and where in its code it crashed. They carry a random number, not your name. \
        Never your documents, their names or anything you search for. You can change this in Settings.
        """
        alert.addButton(withTitle: "Share")
        // Esc also means no.
        alert.addButton(withTitle: "Don’t Share").keyEquivalent = "\u{1b}"
        NSApp.activate()
        usage.setSharing(alert.runModal() == .alertFirstButtonReturn)
    }
}
