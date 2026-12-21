import AppKit
import PDFKit

final class Reader: NSViewController, NSSplitViewDelegate, NSTextFieldDelegate {
    let root = DropSurface()
    let welcome = Welcome()
    let header = Bar()
    let sidebar = Previews()
    let split = NSSplitView()
    let panes = [Pane(), Pane()]
    let tabsView = TabViewport()
    let tabLine = Surface()
    let home = Button("house","Recent Files  ⌘N")
    let showPages = Button("sidebar.left", "Thumbnails  ⌥⌘1")
    let allTabs = Button("chevron.down", "All Tabs")
    let add = Button("plus", "Open Files  ⌘O")
    let findButton = Button("magnifyingglass", "Find  ⌘F")
    let mode = Button("rectangle.on.rectangle", "Page Layout")
    let divide = Button("rectangle.split.2x1", "Split or Merge  ⌘D   ·   Right-click for options")
    let focus = Button("viewfinder", "Focus  ⇧⌘F   ·   Esc to leave")
    let searchBar = Surface()
    let search = NSSearchField()
    let searchNext = Button("chevron.down", "Next Match")
    let searchPrev = Button("chevron.up", "Previous Match")
    let done = Button("xmark", "Close Find")
    let tools = FloatingTools()
    let prev = Button("chevron.left", "Previous Page")
    let next = Button("chevron.right", "Next Page")
    let minus = Button("minus", "Zoom Out")
    let plus = Button("plus", "Zoom In")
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
    var monitor: Any?
    var finding: Bool { !searchBar.isHidden }

    override func loadView() { view = root }
    override func viewDidLoad() {
        super.viewDidLoad()
        root.fill = .canvas
        root.accept = { [weak self] in self?.open($0) }
        welcome.back.invoke = { [weak self] in
            guard let self, let t = self.lastTab ?? self.tabs.last else { return }
            self.select(t)
        }
        welcome.pick = { [weak self] in self?.open([$0]) }
        welcome.compare = { [weak self] url in
            guard let self, let t = self.lastTab ?? self.tabs.last else { return }
            self.select(t)
            self.open([url], beside:true)
        }
        welcome.reload()
        welcome.appear()
        welcome.open.invoke = { [weak self] in self?.choose() }
        welcome.tour.invoke = { [weak self] in self?.sample() }
        sidebar.resize = { [weak self] value in
            guard let self else { return }
            self.previewWidth = max(124,min(420,value))
            UserDefaults.standard.set(self.previewWidth, forKey: "previewWidth")
            self.root.needsLayout = true
        }
        sidebar.navigate = { [weak self] index in
            guard let self, let page = self.pdf.document?.page(at: index) else { return }
            self.pdf.go(to: page)
            self.root.window?.makeFirstResponder(self.pdf)
        }
        split.isVertical = true
        split.dividerStyle = .thin
        split.delegate = self
        split.addArrangedSubview(panes[0])
        for p in panes {
            for event in [Notification.Name.PDFViewPageChanged, .PDFViewScaleChanged] {
                NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: event, object: p.view)
            }
        }
        header.fill = .paper
        header.edge = true
        tabsView.addSubview(tabLine)
        [home,showPages,tabsView,allTabs,add,findButton,mode,divide,focus].forEach { header.addSubview($0) }
        home.invoke = { [weak self] in self?.select(nil) }
        showPages.invoke = { [weak self] in self?.toggleThumbs() }
        allTabs.setIcon("chevron.down",size: 11)
        allTabs.invoke = { [weak self] in
            guard let self else { return }
            let list = NSMenu()
            for item in self.tabs {
                list.option(item.name,checked:item === self.tab) { [weak self] in self?.select(item) }
            }
            list.show(self.allTabs)
        }
        add.context = { [weak self] in
            let m = NSMenu()
            m.option("Recent Files") { [weak self] in self?.select(nil) }
            m.option("Open…") { [weak self] in self?.choose() }
            return m
        }
        add.invoke = { [weak self] in self?.choose() }
        findButton.invoke = { [weak self] in self?.toggleFind() }
        mode.invoke = { [weak self] in self?.modeMenu() }
        divide.invoke = { [weak self] in self?.toggleSplit() }
        divide.context = { [weak self] in self?.splitMenu() ?? NSMenu() }
        focus.invoke = { [weak self] in self?.toggleFocus() }
        rule.fill = .separatorColor
        number.isBezeled = false
        number.drawsBackground = false
        number.alignment = .right
        number.focusRingType = .none
        number.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        number.setAccessibilityLabel("Page number")
        number.delegate = self
        number.target = self
        number.action = #selector(jump)
        total.alignment = .left
        total.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        scale.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        [prev,number,total,next,rule,minus,scale,plus].forEach { tools.controls.addSubview($0) }
        prev.invoke = { [weak self] in self?.pdf.goToPreviousPage(nil) }
        next.invoke = { [weak self] in self?.pdf.goToNextPage(nil) }
        minus.invoke = { [weak self] in self?.zoom(-1) }
        plus.invoke = { [weak self] in self?.zoom(1) }
        scale.invoke = { [weak self] in self?.scaleMenu() }
        searchBar.isHidden = true
        searchBar.fill = .paper
        searchBar.edge = true
        search.placeholderString = "Find in document"
        search.target = self
        search.action = #selector(submitSearch)
        search.sendsWholeSearchString = true
        [search,searchNext,searchPrev,done].forEach { searchBar.addSubview($0) }
        done.invoke = { [weak self] in self?.toggleFind() }
        searchNext.invoke = { [weak self] in self?.find() }
        searchPrev.invoke = { [weak self] in self?.find(backwards: true) }
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        [split,sidebar,tools,header,searchBar,welcome,spinner].forEach { root.addSubview($0) }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown,.keyDown,.mouseMoved,.scrollWheel]) { [weak self] event in
            guard let self, event.window === self.root.window else { return event }
            if event.type == .mouseMoved && self.immersive {
                self.hover(self.root.convert(event.locationInWindow,from:nil))
            }
            if event.type == .keyDown, event.modifierFlags.contains(.command),
               ["+", "=", "-","0"].contains(event.charactersIgnoringModifiers ?? "") {
                let k = event.charactersIgnoringModifiers
                self.zoom(k == "0" ? 0 : (k == "-" ? -1 : 1))
                return nil
            }
            if event.type == .keyDown, event.keyCode == 53 {
                if self.tab == nil, !self.tabs.isEmpty { self.welcome.back.invoke(); return nil }
                if self.finding { self.toggleFind(); return nil }
                if self.focused { self.toggleFocus(); return nil }
            }
            if event.type == .leftMouseDown, self.tab?.views.count == 2 {
                for (i,p) in self.panes.enumerated() where p.bounds.contains(p.convert(event.locationInWindow, from: nil)) {
                    self.activate(i)
                }
            }
            return event
        }
        sync()
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }

    override func viewDidLayout() {
        super.viewDidLayout()
        let w = root.bounds.width, h = root.bounds.height
        guard w > 0, h > 0 else { return }
        welcome.frame = root.bounds
        let top: CGFloat = immersive ? 0 : 48
        let left: CGFloat = thumbnails && !focused ? min(previewWidth,w-405) : 0
        let y = top + (finding && !immersive ? 40 : 0)
        let offset: CGFloat = full && immersive ? 32 : 0
        header.frame = NSRect(x: 0, y: hiddenBars ? -50 : offset, width: w, height: 48)
        home.frame = NSRect(x: 83,y: 9,width: 31,height: 30)
        showPages.frame = NSRect(x: 116, y: 9, width: 32, height: 30)
        let overflow = tabLine.frame.width > w-353
        allTabs.isHidden = !overflow
        allTabs.frame = NSRect(x: w-192,y: 9,width: 28,height: 30)
        tabsView.frame = NSRect(x: 158, y: 9, width: max(0,w-(overflow ? 383 : 353)), height: 30)
        add.frame = NSRect(x: min(tabsView.frame.maxX, 158+tabLine.frame.width)+4, y: 9, width: 29, height: 30)
        for (i,b) in [findButton,mode,divide,focus].enumerated() {
            b.frame = NSRect(x: w-148+CGFloat(i)*35, y: 9, width: 32, height: 30)
        }
        searchBar.frame = NSRect(x: 0, y: 48+offset, width: w, height: 40)
        search.frame = NSRect(x: w-368, y: 5, width: 254, height: 28)
        for (i,b) in [searchPrev,searchNext,done].enumerated() {
            b.frame = NSRect(x: w-108+CGFloat(i)*32, y: 5, width: 28, height: 28)
        }
        sidebar.frame = NSRect(x: 0, y: y, width: max(124,left), height: max(1,h-y))
        split.frame = NSRect(x: left, y: y, width: max(1,w-left), height: max(1,h-y))
        tools.frame = NSRect(x: ((w+left-310)/2).rounded(), y: hiddenBars ? h+10 : h-60, width: 310, height: 42)
        prev.frame = NSRect(x: 6, y: 4, width: 28, height: 28)
        number.frame = NSRect(x: 34,y: 10,width: 40,height: 17)
        total.frame = NSRect(x: 77,y: 10,width: 47,height: 17)
        next.frame = NSRect(x: 124,y: 4,width: 28,height: 28)
        rule.frame = NSRect(x: 159,y: 9,width: 1,height: 18)
        minus.frame = NSRect(x: 167,y: 4,width: 28,height: 28)
        scale.frame = NSRect(x: 195,y: 4,width: 68,height: 28)
        plus.frame = NSRect(x: 263,y: 4,width: 28,height: 28)
        spinner.frame = NSRect(x: w-25, y: h-29, width: 16, height: 16)
    }

    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat,
                   ofSubviewAt dividerIndex: Int) -> CGFloat { splitView.isVertical ? 185 : 135 }
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat,
                   ofSubviewAt dividerIndex: Int) -> CGFloat {
        (splitView.isVertical ? splitView.bounds.width-185 : splitView.bounds.height-135)
    }

    func sync() {
        let empty = tab == nil
        if empty { focused = false; searchBar.isHidden = true }
        if empty && welcome.isHidden { welcome.reload(); welcome.appear() }
        if !empty && !welcome.isHidden { welcome.unload() }
        welcome.isHidden = !empty
        welcome.back.isHidden = tabs.isEmpty
        header.isHidden = empty
        header.alphaValue = hiddenBars ? 0 : 1
        tools.alphaValue = header.alphaValue
        tools.isHidden = header.isHidden
        sidebar.isHidden = empty || focused || !thumbnails
        split.isHidden = empty
        for b in [NSWindow.ButtonType.closeButton,.miniaturizeButton,.zoomButton] {
            root.window?.standardWindowButton(b)?.isHidden = focused
        }
        let dual = tab?.views.count == 2
        divide.selected = dual
        showPages.selected = thumbnails
        findButton.selected = finding
        root.window?.title = tab?.name ?? "Leaf"
        root.needsLayout = true
        root.layoutSubtreeIfNeeded()
        attachSidebar()
        refresh()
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
        if number.currentEditor() == nil { number.stringValue = "\(pane.pageIndex+1)" }
        total.stringValue = "/ \(doc.pageCount)"
        scale.title = "\(Int((pdf.scaleFactor*100).rounded()))%"
        prev.isEnabled = pdf.canGoToPreviousPage
        next.isEnabled = pdf.canGoToNextPage
    }
    @objc func jump() {
        if let doc = pdf.document, let value = Int(number.stringValue), value > 0, value <= doc.pageCount,
           let page = doc.page(at: value-1) { pdf.go(to: page) } else { NSSound.beep() }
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
    func toggleThumbs() {
        guard tab != nil else { return }
        thumbnails = focused || !thumbnails
        focused = false
        sync()
        if thumbnails { sidebar.appear() }
    }
    func toggleFocus() {
        guard tab != nil else { return }
        focused.toggle()
        hovering = false
        searchBar.isHidden = true
        sync()
        if !hiddenBars { header.appear(); tools.appear() }
        root.window?.makeFirstResponder(pdf)
    }
    func toggleFind() {
        guard tab != nil else { return }
        searchBar.isHidden.toggle()
        sync()
        if finding { searchBar.appear(); search.selectText(nil) } else { root.window?.makeFirstResponder(pdf) }
    }
    func zoom(_ direction: Int) {
        guard tab != nil else { return }
        pane.bestFit = direction == 0
        if direction == 0 { pane.fitPage() }
        else if direction > 0 { pdf.zoomIn(nil) }
        else { pdf.zoomOut(nil) }
        refresh()
        pane.showScale()
    }

    func hover(_ point: NSPoint) {
        guard immersive else { return }
        let edge = point.y < (hovering ? (full ? 110 : 78) : (full ? 64 : 32)) ||
            point.y > root.bounds.height - (hovering ? 78 : 32)
        if edge {
            hideTask?.cancel()
            hideTask = nil
            if !hovering { setHover(true) }
        } else if hovering && hideTask == nil {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.hideTask = nil
                if self.immersive && self.number.currentEditor() == nil { self.setHover(false) }
            }
            hideTask = work
            DispatchQueue.main.asyncAfter(deadline: .now()+0.55,execute: work)
        }
    }
    func setHover(_ visible: Bool) {
        hovering = visible
        guard !finding else { return }
        let duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.19
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            header.animator().alphaValue = visible ? 1 : 0
            tools.animator().alphaValue = visible ? 1 : 0
            header.animator().setFrameOrigin(NSPoint(x: 0, y: visible ? (full ? 32 : 0) : -50))
            tools.animator().setFrameOrigin(NSPoint(x: tools.frame.minX, y: root.bounds.height + (visible ? -60 : 10)))
        }
    }
    @objc func submitSearch() { if !search.stringValue.isEmpty { find() } }
    func find(backwards: Bool = false) {
        guard let doc = pdf.document else { return }
        let term = search.stringValue
        if term.isEmpty { if !finding { toggleFind() }; return }
        let options: NSString.CompareOptions = backwards ? [.caseInsensitive,.backwards] : .caseInsensitive
        let last = pdf.currentSelection
        if let result = doc.findString(term, fromSelection: last, withOptions: options)
            ?? (last == nil ? nil : doc.findString(term, fromSelection: nil, withOptions: options)) {
            pdf.setCurrentSelection(result, animate: false)
            pdf.scrollSelectionToVisible(nil)
        } else { NSSound.beep() }
    }
}
