import AppKit

/// The mark and the tab group beside it, as one capsule. The mark opens the library, the name
/// or arrow opens the group menu. At rest there is no shape: it appears around both parts when
/// either is under the pointer, pressed or open.
final class LibraryControl: Surface {
    let library = Button(nil, "Library  ⌘N")
    let group = Button("chevron.down", "Tab Groups")
    /// The library is on screen.
    var isInLibrary = false { didSet { if isInLibrary != oldValue { refresh() } } }
    private static let markWidth: CGFloat = 38
    private static let longestName: CGFloat = 150

    override init(frame: NSRect) {
        super.init(frame: frame)
        library.image = Mark.icon(height: 15)
        library.imagePosition = .imageOnly
        library.contentTintColor = .ink
        group.setIcon("chevron.down", size: 10, weight: .medium)
        group.isQuiet = true
        group.titleInset = 9
        group.cell?.lineBreakMode = .byTruncatingTail
        group.selectionChanged = { [weak self] in self?.refresh() }
        for button in [library, group] {
            button.hovered = { [weak self] _ in self?.refresh() }
            addSubview(button)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Shows the name of the group, or only the arrow for ordinary tabs.
    func show(group name: String?) {
        group.setLabel(name, trailingIcon: true)
        group.setAccessibilityLabel("Tab Groups" + (name.map { ", \($0)" } ?? ""))
        needsLayout = true
    }

    var preferredWidth: CGFloat {
        guard !group.title.isEmpty, let font = group.font else { return Self.markWidth + 28 }
        let name = (group.title as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
        let arrow: CGFloat = 20
        return Self.markWidth + min(Self.longestName, name) + arrow + 2 * group.titleInset
    }

    private func refresh() {
        let isOpen = isInLibrary || group.selected
        let isTouched = library.over || group.over
        fade(to: isOpen ? .selectedFill : (isTouched ? .hoverFill : .clear), border: isOpen || isTouched ? .selectedEdge : nil)
    }

    override func layout() {
        super.layout()
        radius = Shape.radius(for: bounds.size)
        library.frame = NSRect(x: 0, y: 0, width: Self.markWidth, height: bounds.height)
        group.frame = NSRect(x: Self.markWidth, y: 0, width: max(0, bounds.width - Self.markWidth), height: bounds.height)
    }
}
