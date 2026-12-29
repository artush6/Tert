import AppKit
import PDFKit

/// The window's controller: owns the tabs, the panes, the floating controls and the library.
/// Layout lives in Reader+Layout, focus/hover/find/zoom in Reader+Chrome, controls in
/// Reader+Controls, tabs and groups in Tabs/, splits in Splits/ and dragging in Drop/.
final class Reader: NSViewController, NSTextFieldDelegate {
    /// Height of the header. Matches the title bar of a unified toolbar,
    /// so the window buttons sit on the same line as its controls.
    static let barHeight = HeaderLayout.height

    /// The other windows, for moving tabs between them.
    weak var windows: ReaderWindows?
    let root = Surface()
    let drop = DropOverlay()
    let library = Library()
    let header = HeaderBar()
    let fade = EdgeFade()
    let navGroup = Surface()
    let tabGroup = Surface()
    let viewGroup = Surface()
    let sidebar = Sidebar()
    let split = SplitView()
    /// Reused by every tab. A tab with three documents uses the first three.
    var panes: [Pane] = []
    let tabsView = TabViewport()
    let tabLine = Surface()
    /// The selected tab's background. Lives in `tabLine` and slides between tabs.
    let tabPill = Surface()
    /// Shows where a file or tab dragged over the strip would go.
    let dropMarker = Surface()
    let libraryControl = LibraryControl()
    var home: Button { libraryControl.library }
    var groupButton: Button { libraryControl.group }
    let showPages = Button("sidebar.left", "Side Bar  ⌥⌘1")
    let allTabs = Button("chevron.down", "All Tabs")
    let add = Button("plus", "Open Files  ⌘O")
    let findButton = Button("magnifyingglass", "Find  ⌘F")
    let mode = Button(ReadingLayout.vertical.symbol, "Page Layout")
    let divide = Button("rectangle.split.2x1", "Split  ⌘D")
    let focus = Button("arrow.up.left.and.arrow.down.right", "Focus  ⇧⌘F   ·   Esc to leave")
    /// Hidden until there is a new version.
    let updateButton = Button("arrow.down.circle", "")
    let searchBar = Floating()
    let search = NSTextField()
    let searchNext = Button("chevron.down", "Next Match  ⌘G")
    let searchPrev = Button("chevron.up", "Previous Match  ⇧⌘G")
    let done = Button("xmark", "Close Find  Esc")
    let pageControl = PageControl()
    let pageMarks = PageMarks()
    /// The menu that is open.
    var openMenu: OpenMenu?
    let spinner = NSProgressIndicator()

    let ordinaryTabs = TabGroup()
    /// Set by `ReaderWindows`, which gives every window the same list.
    var sharedGroups = TabGroups()
    var namedGroups: [TabGroup] { sharedGroups.all }
    lazy var currentGroup = ordinaryTabs
    var groups: [TabGroup] { [ordinaryTabs] + namedGroups }
    var tabs: [Tab] {
        get { currentGroup.tabs }
        set { currentGroup.tabs = newValue }
    }
    var tab: Tab?
    var pane: Pane { panes[tab?.active ?? 0] }
    var pdf: PDFView { pane.view }
    var focused = false
    var full = false
    /// The pointer called the header back in focus mode or full screen.
    var hovering = false
    var isNearPageControl = false
    var isNearPageMarks = false
    var hideTask: DispatchWorkItem?
    var immersive: Bool { (focused || full) && tab != nil }
    var hiddenBars: Bool { immersive && !hovering && !finding }
    /// Whether the reader wants the side bar. Narrow windows may still leave it out.
    var wantsSidebar = Preferences.sidebarOpen
    /// Opened by hand in a window that is too narrow to open it by itself.
    var openedWhileNarrow = false
    var sidebarWidth = CGFloat(UserDefaults.standard.object(forKey: "previewWidth") as? Double ?? Double(Sidebar.defaultWidth))
    var busy = 0
    var updating = false
    /// True while `place()` runs inside an animation, so frames go through `animator()`.
    var animating = false
    /// Slides under way. The panes report new frames on every step of one.
    var slides = 0
    var isSliding: Bool { slides > 0 }
    /// Keeps the side bar visible while it slides out.
    var sidebarClosing = false
    /// A call to follow the pages is waiting for the end of this run-loop turn.
    var isFollowing = false
    private var modeSymbol = ""
    /// The layout drawn on the split button.
    var shownArrangement: SplitArrangement?
    var selectedTabFrame = NSRect.zero
    var tabItems: [TabItem] = []
    /// The group the strip was built for. Another group's tabs replace it without sliding.
    weak var shownGroup: TabGroup?
    /// The strip width the tabs were last sized for.
    var builtStripRoom: CGFloat = -1
    var monitor: Any?
    var finding: Bool { !searchBar.isHidden && !isClosingSearch }
    /// The find field is fading out.
    var isClosingSearch = false

    override func loadView() { view = root }
    override func viewDidLoad() {
        super.viewDidLoad()
        root.fill = .canvas
        setUpLibrary()
        setUpGroups()
        setUpSidebar()
        setUpSplit()
        setUpHeader()
        setUpPageTools()
        setUpFind()
        setUpDrop()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        [split, fade, sidebar, pageMarks, pageControl, library, header, searchBar, spinner, drop].forEach { root.addSubview($0) }
        NotificationCenter.default.addObserver(forName: Preferences.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.applyPreferences()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(showUpdate), name: UpdateChecker.didChange, object: nil)
        NotificationCenter.default.addObserver(forName: Book.contentsFound, object: nil, queue: .main) { [weak self] note in
            guard let self, let book = self.activeBook, note.object as? Book === book else { return }
            self.sidebar.showContents(of: book)
            // The page marks show the headings too.
            self.root.needsLayout = true
            self.followPages()
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown, .mouseMoved]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        sync()
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }

    private func setUpSidebar() {
        sidebar.resize = { [weak self] value in
            guard let self else { return }
            self.sidebarWidth = max(Sidebar.minimumWidth, min(Sidebar.maximumWidth, value))
            // The key is older than the side bar's name and keeps people's width.
            UserDefaults.standard.set(self.sidebarWidth, forKey: "previewWidth")
            self.root.needsLayout = true
        }
        sidebar.openEntry = { [weak self] in self?.go(to: $0) }
        sidebar.openPage = { [weak self] index in
            guard let self, let page = self.pdf.document?.page(at: index) else { return }
            self.pdf.go(to: page)
            self.root.window?.makeFirstResponder(self.pdf)
        }
    }

    /// Brings every control in line with the current state, then lays out.
    func sync(animated: Bool = false) {
        let empty = tab == nil
        if empty { focused = false; searchBar.isHidden = true }
        if empty && library.isHidden { library.reload() }
        if !empty && !library.isHidden { library.unload() }
        library.isHidden = !empty
        libraryControl.isInLibrary = empty
        libraryControl.show(group: currentGroup.name)
        // The rest of the header stays, so the tabs keep their place.
        viewGroup.isHidden = empty
        showPages.isEnabled = !empty
        fade.isHidden = empty
        pageControl.isHidden = empty
        if empty { pageMarks.isHidden = true }
        split.isHidden = empty
        showWindowButtons(!focused, animated: animated)
        updateSplitButton()
        showPages.selected = isSidebarOpen
        findButton.selected = finding
        root.window?.title = tab?.name ?? "Tert"
        if animated { animateLayout() } else {
            root.needsLayout = true
            root.layoutSubtreeIfNeeded()
        }
        attachSidebar()
        refresh()
    }

    var activeBook: Book? { tab.map { $0.views[$0.active].book } }

    func attachSidebar() {
        guard !updating else { return }
        activeBook?.findContents()
        sidebar.connect(sidebar.isHidden ? nil : activeBook)
    }

    @objc func refresh() {
        guard !updating, let doc = pdf.document else { return }
        if pane.bestFit && pane.fitScale > 0 && abs(pane.fitScale - pdf.scaleFactor) > 0.001 {
            pane.bestFit = false
        }
        pageControl.show(page: pane.pageIndex + 1, of: doc.pageCount, scale: pdf.scaleFactor)
        pageControl.previous.isEnabled = pdf.canGoToPreviousPage
        pageControl.next.isEnabled = pdf.canGoToNextPage
        followPages()
        if modeSymbol != pane.style.symbol {
            modeSymbol = pane.style.symbol
            mode.setIcon(modeSymbol, fallback: "rectangle.portrait")
        }
    }
    @objc func jump() {
        let number = pageControl.number
        pane.heldEntry = nil
        if let doc = pdf.document, let value = Int(number.stringValue), value > 0, value <= doc.pageCount,
           let page = doc.page(at: value - 1) { pdf.go(to: page) } else { NSSound.beep() }
        root.window?.makeFirstResponder(pdf)
        refresh()
    }
    func controlTextDidEndEditing(_ obj: Notification) {
        DispatchQueue.main.async {
            self.refresh()
            self.pageControl.finishEditing()
        }
    }
    func activate(_ i: Int) {
        guard let tab, tab.views.indices.contains(i), tab.active != i else { return }
        tab.active = i
        updateTabs()
        attachSidebar()
        movePageTools()
        root.window?.makeFirstResponder(pdf)
        refresh()
        refillMenu()
    }
}
