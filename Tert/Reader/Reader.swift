import AppKit
import PDFKit

/// The window's controller: owns the tabs, the panes, the floating controls and the welcome
/// screen. Layout lives in Reader+Layout, focus/hover/find/zoom in Reader+Chrome, controls in
/// Reader+Controls, tabs and groups in Tabs/, splits in Splits/ and dragging in Drop/.
final class Reader: NSViewController, NSTextFieldDelegate {
    /// Height of the floating header. Matches the title bar of a unified toolbar,
    /// so the window buttons sit on the same line as the glass groups.
    static let barHeight = HeaderLayout.height

    /// The other windows, for moving tabs between them.
    weak var windows: ReaderWindows?
    let root = Surface()
    let drop = DropOverlay()
    let welcome = Welcome()
    let header = HeaderBar()
    let fade = EdgeFade()
    let navGroup = Glass()
    let tabGroup = Glass()
    let viewGroup = Glass()
    let sidebar = Previews()
    let split = SplitView()
    /// Reused by every tab. A tab with three documents uses the first three.
    var panes: [Pane] = []
    let tabsView = TabViewport()
    let tabLine = Surface()
    /// The selected tab's background. Lives in `tabLine` and slides between tabs.
    let tabPill = Surface()
    /// The short line under the active side of a split tab.
    let paneMarker = Surface()
    /// Shows where a file or tab dragged over the strip would go.
    let dropMarker = Surface()
    let groupButton = Button("chevron.down", "Tab Groups")
    let home = Button("square.grid.2x2", "Recent Files  ⌘N")
    let showPages = Button("sidebar.left", "Thumbnails  ⌥⌘1")
    let allTabs = Button("chevron.down", "All Tabs")
    let add = Button("plus", "Open Files  ⌘O")
    let findButton = Button("magnifyingglass", "Find  ⌘F")
    let mode = Button(ReadingLayout.vertical.symbol, "Page Layout")
    let divide = Button("rectangle.split.2x1", "Split Layouts   ·   ⌘D splits")
    let focus = Button("arrow.up.left.and.arrow.down.right", "Focus  ⇧⌘F   ·   Esc to leave")
    let searchBar = Glass()
    let search = NSSearchField()
    let searchNext = Button("chevron.down", "Next Match  ⌘G")
    let searchPrev = Button("chevron.up", "Previous Match  ⇧⌘G")
    let done = Button("xmark", "Close Find  Esc")
    let tools = Glass()
    let prev = Button("chevron.left", "Previous Page")
    let next = Button("chevron.right", "Next Page")
    let minus = Button("minus", "Zoom Out  ⌘−")
    let plus = Button("plus", "Zoom In  ⌘+")
    let scale = Button(nil, "Zoom and Fit")
    let number = NSTextField()
    let total = label("", 12, color: .secondaryLabelColor)
    let rule = Surface()
    let spinner = NSProgressIndicator()

    let ordinaryTabs = TabGroup()
    var namedGroups: [TabGroup] = []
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
    var hovering = false
    var hideTask: DispatchWorkItem?
    var immersive: Bool { (focused || full) && tab != nil }
    var hiddenBars: Bool { immersive && !hovering && !finding }
    var thumbnails = false
    var previewWidth = CGFloat(UserDefaults.standard.object(forKey: "previewWidth") as? Double ?? 180)
    var busy = 0
    var updating = false
    /// True while `place()` runs inside an animation, so frames go through `animator()`.
    var animating = false
    /// Keeps the sidebar visible while it slides out.
    var sidebarClosing = false
    private var modeSymbol = ""
    /// The layout drawn on the split button.
    var shownArrangement: SplitArrangement?
    var selectedTabFrame = NSRect.zero
    var tabItems: [TabItem] = []
    /// The strip width the tabs were last sized for.
    var builtStripRoom: CGFloat = -1
    var monitor: Any?
    var finding: Bool { !searchBar.isHidden }

    override func loadView() { view = root }
    override func viewDidLoad() {
        super.viewDidLoad()
        root.fill = .canvas
        setUpWelcome()
        setUpGroups()
        setUpSidebar()
        setUpSplit()
        setUpHeader()
        setUpTools()
        setUpFind()
        setUpDrop()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        [split, sidebar, fade, tools, header, searchBar, welcome, spinner, drop].forEach { root.addSubview($0) }
        NotificationCenter.default.addObserver(forName: Preferences.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.applyPreferences()
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .keyDown, .mouseMoved]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        sync()
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }

    private func setUpWelcome() {
        welcome.back.invoke = { [weak self] in
            guard let self, let t = self.currentGroup.selection else { return }
            self.select(t)
        }
        welcome.pick = { [weak self] in self?.open([$0]) }
        welcome.compare = { [weak self] url in
            guard let self, let t = self.currentGroup.selection else { return }
            self.select(t)
            self.open([url], placement: .split(.right))
        }
        welcome.reload()
        welcome.open.invoke = { [weak self] in self?.choose() }
        welcome.tour.invoke = { [weak self] in self?.sample() }
    }

    private func setUpSidebar() {
        sidebar.resize = { [weak self] value in
            guard let self else { return }
            self.previewWidth = max(124, min(420, value))
            UserDefaults.standard.set(self.previewWidth, forKey: "previewWidth")
            self.root.needsLayout = true
        }
        sidebar.navigate = { [weak self] index in
            guard let self, let page = self.pdf.document?.page(at: index) else { return }
            self.pdf.go(to: page)
            self.root.window?.makeFirstResponder(self.pdf)
        }
    }

    /// Brings every control in line with the current state, then lays out.
    func sync(animated: Bool = false) {
        let empty = tab == nil
        if empty { focused = false; searchBar.isHidden = true }
        let showWelcome = empty && welcome.isHidden
        if showWelcome { welcome.reload() }
        if !empty && !welcome.isHidden { welcome.unload() }
        welcome.isHidden = !empty
        welcome.back.isHidden = tabs.isEmpty
        refreshGroupTitle()
        header.isHidden = empty
        fade.isHidden = empty
        tools.isHidden = empty
        if !sidebarClosing { sidebar.isHidden = empty || focused || !thumbnails }
        split.isHidden = empty
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            root.window?.standardWindowButton(b)?.isHidden = focused
        }
        updateSplitButton()
        showPages.selected = thumbnails
        findButton.selected = finding
        root.window?.title = tab?.name ?? "Tert"
        if animated { animateLayout() } else {
            root.needsLayout = true
            root.layoutSubtreeIfNeeded()
        }
        attachSidebar()
        refresh()
        if showWelcome { welcome.cascade() }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        if tab == nil { welcome.cascade() }
    }

    func attachSidebar() {
        if !updating { sidebar.connect(sidebar.isHidden ? nil : pdf.document) }
    }

    @objc func refresh() {
        guard !updating, let doc = pdf.document else { return }
        if pane.bestFit && pane.fitScale > 0 && abs(pane.fitScale - pdf.scaleFactor) > 0.001 {
            pane.bestFit = false
        }
        sidebar.highlight(pane.pageIndex)
        if number.currentEditor() == nil { number.stringValue = "\(pane.pageIndex + 1)" }
        total.stringValue = "/ \(doc.pageCount)"
        scale.title = "\(Int((pdf.scaleFactor * 100).rounded()))%"
        prev.isEnabled = pdf.canGoToPreviousPage
        next.isEnabled = pdf.canGoToNextPage
        if modeSymbol != pane.style.symbol {
            modeSymbol = pane.style.symbol
            mode.setIcon(modeSymbol, fallback: "rectangle.portrait")
        }
    }
    @objc func jump() {
        if let doc = pdf.document, let value = Int(number.stringValue), value > 0, value <= doc.pageCount,
           let page = doc.page(at: value - 1) { pdf.go(to: page) } else { NSSound.beep() }
        root.window?.makeFirstResponder(pdf)
        refresh()
    }
    func controlTextDidEndEditing(_ obj: Notification) { DispatchQueue.main.async { self.refresh() } }
    func activate(_ i: Int) {
        guard let tab, tab.views.indices.contains(i), tab.active != i else { return }
        tab.active = i
        updateTabs()
        attachSidebar()
        root.window?.makeFirstResponder(pdf)
        refresh()
    }
}
