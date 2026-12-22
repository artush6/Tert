import AppKit
import PDFKit

extension Reader {
    func choose(beside: Bool = false, replace: Int? = nil) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = Importer.types
        panel.allowsMultipleSelection = !beside && replace == nil
        panel.canChooseDirectories = false
        panel.prompt = beside ? "Open in Split" : "Open"
        guard let window = root.window else { return }
        panel.beginSheetModal(for: window) { response in
            if response == .OK { self.open(panel.urls, beside: beside, replace: replace) }
        }
    }

    func sample() {
        if let url = Bundle.main.url(forResource: "First Pages", withExtension: "pdf") { open([url]) }
    }

    func open(_ urls: [URL], beside: Bool = false, replace: Int? = nil) {
        open(urls, in: currentGroup, beside: beside, replace: replace)
    }

    private func open(_ urls: [URL], in destination: TabGroup, beside: Bool = false, replace: Int? = nil) {
        guard let url = urls.first else { return }
        let target = tab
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
                        } else if beside, target != nil, target === self.tab {
                            self.showBeside(Position(book: book))
                        } else if let i = replace, let target, target === self.tab, target.views.indices.contains(i) {
                            self.save()
                            target.views[i] = Position(book: book)
                            target.active = i
                            self.render()
                        } else {
                            let t = Tab(book)
                            self.tabs.append(t)
                            self.select(t)
                        }
                        if !url.path.hasPrefix(Bundle.main.bundlePath) {
                            NSDocumentController.shared.noteNewRecentDocumentURL(url)
                        }
                    }
                } catch {
                    let alert = NSAlert()
                    alert.messageText = "Couldn’t open \(url.lastPathComponent)"
                    alert.informativeText = error.localizedDescription
                    alert.runModal()
                }
                if urls.count > 1 { self.open(Array(urls.dropFirst()), in: destination) }
            }
        }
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
