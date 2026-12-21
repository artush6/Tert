import AppKit
import PDFKit

/// The window's controller: owns the tabs, the two panes, the floating controls and
/// the welcome screen. Layout lives in Reader+Layout, focus/hover/find/zoom in
/// Reader+Chrome, tabs and splits in Reader+Tabs, opening files in Reader+Files.
final class Reader: NSViewController, NSSplitViewDelegate, NSTextFieldDelegate {
    /// Height of the floating header. Matches the title bar of a unified toolbar,
    /// so the window buttons sit on the same line as the glass groups.
    static let barHeight: CGFloat = 52

    let root = DropSurface()
    let welcome = Welcome()
    let header = HeaderBar()
    let fade = EdgeFade()
    let navGroup = Glass()
    let tabGroup = Glass()
    let viewGroup = Glass()
    let sidebar = Previews()
    let split = NSSplitView()
    let panes = [Pane(), Pane()]
    let tabsView = TabViewport()
    let tabLine = Surface()
    /// The selected tab's background. Lives in `tabLine` and slides between tabs.
    let tabPill = Surface()
    /// The short line under the active side of a split tab.
    let paneMarker = Surface()
    let home = Button("square.grid.2x2", "Recent Files  ⌘N")
    let showPages = Button("sidebar.left", "Thumbnails  ⌥⌘1")
    let allTabs = Button("chevron.down", "All Tabs")
    let add = Button("plus", "Open Files  ⌘O")
    let findButton = Button("magnifyingglass", "Find  ⌘F")
    let mode = Button(ReadingLayout.vertical.symbol, "Page Layout")
    let divide = Button("rectangle.split.2x1", "Split  ⌘D   ·   Right-click for options")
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

    var tabs: [Tab] = []
    weak var lastTab: Tab?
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
    var modeSymbol = ""
    /// The strip width the tabs were last sized for.
    var builtStripRoom: CGFloat = -1
    var monitor: Any?
    var finding: Bool { !searchBar.isHidden }

    override func loadView() { view = root }
    override func viewDidLoad() {
        super.viewDidLoad()
        root.fill = .canvas
        root.accept = { [weak self] in self?.open($0) }
        setUpWelcome()
        setUpSidebar()
        setUpSplit()
        setUpHeader()
        setUpTools()
        setUpFind()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        [split, sidebar, fade, tools, header, searchBar, welcome, spinner].forEach { root.addSubview($0) }
        NotificationCenter.default.addObserver(forName: Preferences.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.applyPreferences()
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .keyDown, .mouseMoved]) { [weak self] event in
            self?.handle(event) ?? event
        }
        sync()
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }

    private func setUpWelcome() {
        welcome.back.invoke = { [weak self] in
            guard let self, let t = self.lastTab ?? self.tabs.last else { return }
            self.select(t)
        }
        welcome.pick = { [weak self] in self?.open([$0]) }
        welcome.compare = { [weak self] url in
            guard let self, let t = self.lastTab ?? self.tabs.last else { return }
            self.select(t)
            self.open([url], beside: true)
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

    private func setUpSplit() {
        split.isVertical = true
        split.dividerStyle = .thin
        split.delegate = self
        split.addArrangedSubview(panes[0])
        for p in panes {
            for event in [Notification.Name.PDFViewPageChanged, .PDFViewScaleChanged] {
                NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: event, object: p.view)
            }
        }
    }

    private func setUpHeader() {
        header.scrollTarget = { [weak self] point in
            guard let self else { return nil }
            let p = self.header.convert(point, to: self.root)
            return self.panes.first { $0.superview != nil && $0.convert($0.bounds, to: self.root).contains(p) }?.view
        }
        [showPages, home].forEach { navGroup.content.addSubview($0) }
        tabPill.radius = 14
        tabPill.fill = .selectedFill
        paneMarker.radius = 1
        paneMarker.fill = .ink
        tabLine.addSubview(tabPill)
        tabLine.addSubview(paneMarker)
        tabsView.addSubview(tabLine)
        [tabsView, add, allTabs].forEach { tabGroup.content.addSubview($0) }
        [findButton, mode, divide, focus].forEach { viewGroup.content.addSubview($0) }
        [navGroup, tabGroup, viewGroup].forEach { header.addSubview($0) }
        home.invoke = { [weak self] in self?.select(nil) }
        showPages.invoke = { [weak self] in self?.toggleThumbs() }
        allTabs.setIcon("chevron.down", size: 11, weight: .medium)
        allTabs.invoke = { [weak self] in
            guard let self else { return }
            let list = NSMenu()
            for item in self.tabs {
                list.option(item.name, checked: item === self.tab) { [weak self] in self?.select(item) }
            }
            list.show(self.allTabs)
        }
        add.setIcon("plus", size: 13, weight: .medium)
        add.context = { [weak self] in
            let m = NSMenu()
            m.option("Recent Files", symbol: "square.grid.2x2") { [weak self] in self?.select(nil) }
            m.option("Open…", symbol: "folder") { [weak self] in self?.choose() }
            m.option("Open in Split…", symbol: "rectangle.split.2x1") { [weak self] in self?.choose(beside: true) }
            return m
        }
        add.invoke = { [weak self] in self?.choose() }
        findButton.invoke = { [weak self] in self?.toggleFind() }
        mode.invoke = { [weak self] in self?.modeMenu() }
        divide.invoke = { [weak self] in self?.toggleSplit() }
        divide.context = { [weak self] in self?.splitMenu() ?? NSMenu() }
        focus.invoke = { [weak self] in self?.toggleFocus() }
    }

    private func setUpTools() {
        rule.fill = .separatorColor
        number.isBezeled = false
        number.drawsBackground = false
        number.alignment = .right
        number.focusRingType = .none
        number.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        number.textColor = .ink
        number.setAccessibilityLabel("Page number")
        number.delegate = self
        number.target = self
        number.action = #selector(jump)
        total.alignment = .left
        total.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
        scale.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        scale.cornerRadius = 14
        for b in [prev, next] { b.setIcon(b === prev ? "chevron.left" : "chevron.right", size: 13, weight: .semibold) }
        for b in [minus, plus] { b.setIcon(b === minus ? "minus" : "plus", size: 13, weight: .medium) }
        [prev, number, total, next, rule, minus, scale, plus].forEach { tools.content.addSubview($0) }
        prev.invoke = { [weak self] in self?.pdf.goToPreviousPage(nil) }
        next.invoke = { [weak self] in self?.pdf.goToNextPage(nil) }
        minus.invoke = { [weak self] in self?.zoom(-1) }
        plus.invoke = { [weak self] in self?.zoom(1) }
        scale.invoke = { [weak self] in self?.scaleMenu() }
    }

    private func setUpFind() {
        searchBar.isHidden = true
        search.placeholderString = "Find in document"
        search.target = self
        search.action = #selector(submitSearch)
        search.sendsWholeSearchString = true
        search.focusRingType = .none
        for b in [searchNext, searchPrev] { b.setIcon(b === searchNext ? "chevron.down" : "chevron.up", size: 12, weight: .semibold) }
        done.setIcon("xmark", size: 11, weight: .semibold)
        [search, searchPrev, searchNext, done].forEach { searchBar.content.addSubview($0) }
        done.invoke = { [weak self] in self?.toggleFind() }
        searchNext.invoke = { [weak self] in self?.find() }
        searchPrev.invoke = { [weak self] in self?.find(backwards: true) }
    }

    /// Window-wide keys and clicks: zoom shortcuts, Escape, hover reveal, choosing a pane.
    private func handle(_ event: NSEvent) -> NSEvent? {
        guard event.window === root.window else { return event }
        if event.type == .mouseMoved && immersive {
            hover(root.convert(event.locationInWindow, from: nil))
        }
        if event.type == .keyDown, event.modifierFlags.contains(.command),
           ["+", "=", "-", "0"].contains(event.charactersIgnoringModifiers ?? "") {
            let k = event.charactersIgnoringModifiers
            zoom(k == "0" ? 0 : (k == "-" ? -1 : 1))
            return nil
        }
        if event.type == .keyDown, event.keyCode == 53 {
            if tab == nil, !tabs.isEmpty { welcome.back.invoke(); return nil }
            if finding { toggleFind(); return nil }
            if focused { toggleFocus(); return nil }
        }
        if event.type == .leftMouseDown, tab?.views.count == 2 {
            for (i, p) in panes.enumerated() where p.bounds.contains(p.convert(event.locationInWindow, from: nil)) {
                activate(i)
            }
        }
        return event
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        place()
    }

    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat,
                   ofSubviewAt dividerIndex: Int) -> CGFloat { splitView.isVertical ? 185 : 135 }
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat,
                   ofSubviewAt dividerIndex: Int) -> CGFloat {
        (splitView.isVertical ? splitView.bounds.width - 185 : splitView.bounds.height - 135)
    }
    func splitViewDidResizeSubviews(_ notification: Notification) { applyInsets() }

    /// Brings every control in line with the current state, then lays out.
    func sync(animated: Bool = false) {
        let empty = tab == nil
        if empty { focused = false; searchBar.isHidden = true }
        let showWelcome = empty && welcome.isHidden
        if showWelcome { welcome.reload() }
        if !empty && !welcome.isHidden { welcome.unload() }
        welcome.isHidden = !empty
        welcome.back.isHidden = tabs.isEmpty
        header.isHidden = empty
        fade.isHidden = empty
        tools.isHidden = empty
        if !sidebarClosing { sidebar.isHidden = empty || focused || !thumbnails }
        split.isHidden = empty
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            root.window?.standardWindowButton(b)?.isHidden = focused
        }
        let dual = tab?.views.count == 2
        divide.selected = dual
        let vertical = !dual || tab?.sideBySide != false
        divide.setIcon(vertical ? (dual ? "rectangle.split.2x1.fill" : "rectangle.split.2x1")
                                : "rectangle.split.1x2.fill")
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
