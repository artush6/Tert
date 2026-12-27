import AppKit
import PDFKit

/// The column at the left of the pages. Shows the contents or the thumbnails of the active
/// pane's document. Drag its right edge to resize it.
final class Sidebar: Surface {
    enum Section: Int, CaseIterable {
        case contents, thumbnails
        var title: String { self == .contents ? "Contents" : "Thumbnails" }
    }

    static let minimumWidth: CGFloat = 206
    static let maximumWidth: CGFloat = 420
    static let defaultWidth: CGFloat = 232

    /// Receives the width the reader dragged to.
    var resize: (CGFloat) -> Void = { _ in }
    var openPage: (Int) -> Void = { _ in }
    var openEntry: (ContentsEntry) -> Void = { _ in }

    let contents = ContentsList()
    let previews = Previews()
    private(set) var section = Section.contents
    private var preferred = Section.contents
    private let buttons = Section.allCases.map { Button(nil, $0.title) }
    private let line = Surface()
    private let grip = Grip()
    private weak var book: Book?

    override init(frame: NSRect) {
        super.init(frame: frame)
        fill = .canvas
        line.fill = .divider
        for (button, section) in zip(buttons, Section.allCases) {
            button.invoke = { [weak self] in
                guard let self, self.section != section else { return }
                self.preferred = section
                Motion.crossfade(self, duration: Motion.hover)
                self.showSection()
            }
            addSubview(button)
        }
        contents.choose = { [weak self] in self?.openEntry($0) }
        previews.navigate = { [weak self] in self?.openPage($0) }
        grip.resize = { [weak self] in self?.resize($0) }
        [contents, previews, line, grip].forEach { addSubview($0) }
        showSection()
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Follows the active pane. Nil releases the document while the side bar is hidden.
    func connect(_ book: Book?) {
        previews.connect(book?.pdf)
        guard book !== self.book else { return }
        self.book = book
        contents.entries = book?.contents ?? []
        showSection()
    }

    /// Its headings were found after it opened.
    func showContents(of book: Book) {
        guard book === self.book else { return }
        contents.entries = book.contents
        Motion.crossfade(self, duration: Motion.hover)
        showSection()
    }

    /// Marks the place being read. `height` is where reading continues on the page.
    func follow(held: ContentsEntry?, page: Int, height: CGFloat) {
        previews.highlight(page)
        contents.follow(held: held, page: page, height: height)
    }

    /// A document without contents shows its thumbnails, and nothing to choose from. The choice
    /// stays for the next document.
    private func showSection() {
        let hasContents = !contents.entries.isEmpty
        section = hasContents ? preferred : .thumbnails
        contents.isHidden = section != .contents
        previews.isHidden = section != .thumbnails
        for (button, item) in zip(buttons, Section.allCases) {
            button.isHidden = !hasContents
            button.selected = item == section
            button.setTitle(item.title, size: 13, weight: .regular,
                            color: item == section ? .ink : .secondaryLabelColor)
            button.toolTip = nil
            button.setAccessibilitySelected(item == section)
        }
        previews.needsLayout = true
        needsLayout = true
        contents.revealCurrent()
    }

    override func layout() {
        super.layout()
        var start: CGFloat = 12
        for button in buttons {
            let width = button.attributedTitle.size().width.rounded(.up) + 28
            button.frame = NSRect(x: start, y: 6, width: width, height: 32)
            start = button.frame.maxX + 4
        }
        let top: CGFloat = contents.entries.isEmpty ? 6 : 50
        let list = NSRect(x: 0, y: top, width: bounds.width - 1, height: max(0, bounds.height - top))
        contents.frame = list
        previews.frame = list
        line.frame = NSRect(x: bounds.width - 1, y: 0, width: 1, height: bounds.height)
        grip.frame = NSRect(x: bounds.width - 6, y: 0, width: 6, height: bounds.height)
    }
}
