import AppKit
import PDFKit

extension Reader {
    func choose(placement: FilePlacement = .newTab()) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = Importer.types
        panel.canChooseDirectories = false
        panel.prompt = "Open"
        switch placement {
        case .newTab: panel.allowsMultipleSelection = true
        case .split: panel.prompt = "Open in Split"
        case .replace: break
        }
        guard let window = root.window else { return }
        panel.beginSheetModal(for: window) { response in
            if response == .OK { self.open(panel.urls, placement: placement) }
        }
    }

    func sample() {
        if let url = Bundle.main.url(forResource: "First Pages", withExtension: "pdf") { open([url]) }
    }

    /// The placement applies to the first file. The others open as tabs after it.
    func open(_ urls: [URL], placement: FilePlacement = .newTab()) {
        if !urls.isEmpty { UsageReporter.shared.used(.openFile) }
        open(urls, in: currentGroup, placement: placement)
    }

    private func open(_ urls: [URL], in destination: TabGroup, placement: FilePlacement) {
        guard let url = urls.first else { return }
        let target = tab
        // Files dropped between two tabs stay together, in order.
        var following = FilePlacement.newTab()
        if case .newTab(let index?) = placement { following = .newTab(at: index + 1) }
        let existing = groups.flatMap(\.tabs).flatMap(\.views).map(\.book).first { $0.url == url }
        busy += 1
        spinner.startAnimation(nil)
        Importer.queue.async {
            let result = Result { try existing ?? Importer.load(url) }
            DispatchQueue.main.async {
                self.busy -= 1
                if self.busy == 0 { self.spinner.stopAnimation(nil) }
                do {
                    let book = try result.get()
                    if !book.pdf.isLocked || self.unlock(book) {
                        // Keep a batch together if the user switches groups during import.
                        let group = self.groups.first { $0 === destination } ?? self.ordinaryTabs
                        if group !== self.currentGroup {
                            let opened = Tab(book)
                            group.tabs.append(opened)
                            group.selected = opened
                            self.windows?.window(showing: group)?.reader.groupReceivedTabs()
                        } else {
                            self.show(book, placement: placement, in: target)
                        }
                        if !url.path.hasPrefix(Bundle.main.bundlePath) {
                            ReadingHistory.shared.note(url, aspect: book.aspect)
                            // For the menu of the Dock icon.
                            NSDocumentController.shared.noteNewRecentDocumentURL(url)
                        }
                    }
                } catch {
                    let alert = NSAlert()
                    alert.messageText = "Couldn’t open \(url.lastPathComponent)"
                    alert.informativeText = error.localizedDescription
                    alert.runModal()
                }
                if urls.count > 1 { self.open(Array(urls.dropFirst()), in: destination, placement: following) }
            }
        }
    }

    /// `target` is the tab that was open when the file was chosen. If the user has moved to
    /// another tab since, leave that one alone and open the file in a tab of its own.
    private func show(_ book: Book, placement: FilePlacement, in target: Tab?) {
        if let target, target === tab {
            switch placement {
            case .split(let edge, let side) where target.canSplit:
                addPane(Position(book: book), at: edge, of: side)
                return
            case .replace(let side) where target.views.indices.contains(side):
                show(Position(book: book), in: side)
                return
            case .split, .replace, .newTab:
                break
            }
        }
        let opened = Tab(book)
        var index = tabs.count
        if case .newTab(let position?) = placement { index = min(max(0, position), tabs.count) }
        tabs.insert(opened, at: index)
        select(opened)
    }

    private func unlock(_ book: Book) -> Bool {
        let alert = NSAlert()
        alert.messageText = book.name
        alert.informativeText = "Enter the document password."
        let field = NSSecureTextField(frame: NSRect(x: 0,y: 0,width: 240,height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: "Unlock")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        while alert.runModal() == .alertFirstButtonReturn {
            if book.pdf.unlock(withPassword: field.stringValue) { return true }
            field.stringValue = ""
            alert.informativeText = "Incorrect password. Try again."
        }
        return false
    }
}
