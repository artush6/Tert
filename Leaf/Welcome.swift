import AppKit
import PDFKit
import QuickLookThumbnailing

private final class RecentFile: Surface {
    let url: URL
    let preview = Surface()
    let artwork = NSImageView()
    let name = label("",13)
    let detail = label("",11,color:.secondaryLabelColor)
    let pin = Button("pin", "Pin File")
    let open = Button(nil, "Open")
    var list = false { didSet { if list != oldValue { needsLayout = true } } }
    private var request: QLThumbnailGenerator.Request?
    private var tracking: NSTrackingArea?
    private var pinned: Bool
    private var loaded = false

    init(url: URL, pinned: Bool) {
        self.url = url
        self.pinned = pinned
        super.init(frame:.zero)
        preview.radius = 13
        preview.fill = .gray(0.935,0.205)
        name.stringValue = url.deletingPathExtension().lastPathComponent
        name.font = .systemFont(ofSize:13,weight:.medium)
        detail.stringValue = url.pathExtension.uppercased()
        pin.setIcon(pinned ? "pin.fill" : "pin",size:12)
        pin.toolTip = pinned ? "Unpin File" : "Pin File"
        pin.setAccessibilityLabel(pin.toolTip)
        pin.alphaValue = pinned ? 1 : 0
        open.setAccessibilityLabel(url.lastPathComponent)
        open.toolTip = url.path
        artwork.imageScaling = .scaleProportionallyUpOrDown
        artwork.image = NSImage(systemSymbolName:"doc.text",accessibilityDescription:nil)
        artwork.contentTintColor = .tertiaryLabelColor
        artwork.imageScaling = .scaleProportionallyDown
        addSubview(preview)
        preview.addSubview(artwork)
        [name,detail,open,pin].forEach { addSubview($0) }
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { if let request { QLThumbnailGenerator.shared.cancel(request) } }

    func loadThumbnail() {
        guard !loaded else { return }
        loaded = true
        let request = QLThumbnailGenerator.Request(fileAt:url, size:CGSize(width:210,height:210),
            scale:window?.backingScaleFactor ?? 2, representationTypes:.thumbnail)
        self.request = request
        QLThumbnailGenerator.shared.generateBestRepresentation(for:request) { [weak self] result,_ in
            DispatchQueue.main.async {
                guard let self else { return }
                if let result {
                    self.artwork.image = result.nsImage
                    self.artwork.imageScaling = .scaleProportionallyUpOrDown
                    self.artwork.contentTintColor = nil
                    self.artwork.appear()
                } else {
                    self.artwork.image = NSWorkspace.shared.icon(forFile:self.url.path)
                }
                self.request = nil
            }
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect:.zero,options:[.inVisibleRect,.mouseEnteredAndExited,.activeInKeyWindow],owner:self)
        tracking = area
        addTrackingArea(area)
    }
    override func mouseEntered(with event:NSEvent) { pin.transition(to:1,duration:0.11) }
    override func mouseExited(with event:NSEvent) { if !pinned { pin.transition(to:0,duration:0.11) } }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        guard w > 0 else { return }
        open.frame = bounds
        name.alignment = list ? .left : .center
        detail.alignment = name.alignment
        preview.radius = list ? 6 : 12
        if list {
            preview.frame = NSRect(x: 8,y: 6,width: 42,height: 48)
            artwork.frame = preview.bounds.insetBy(dx:4,dy:4)
            name.frame = NSRect(x: 66,y: 12,width: w-130,height: 19)
            detail.frame = NSRect(x: 66,y: 33,width: w-130,height: 16)
        } else {
            preview.frame = NSRect(x:0,y:0,width:w,height:h-52)
            artwork.frame = preview.bounds.insetBy(dx:15,dy:13)
            name.frame = NSRect(x:3,y:h-42,width:w-6,height:19)
            detail.frame = NSRect(x:3,y:h-22,width:w-6,height:16)
        }
        pin.frame = NSRect(x:w-31,y:list ? 17 : 5,width:26,height:26)
    }
}

final class Welcome: Surface {
    let back = Button("chevron.left","Return to Open Tabs")
    let open = Button(nil,"Open Documents")
    let tour = Button(nil,"Open First Pages")
    let mark = Mark()
    let title = label("Leaf",36)
    let heading = label("Recent Files",22)
    let grid = Button("square.grid.2x2", "Grid View")
    let list = Button("list.bullet", "List View")
    let sort = Button("arrow.up.arrow.down","Sort Recent Files")
    let scroll = NSScrollView()
    let content = Surface()
    let empty = label("Open a document or drop it here to get started.",14,color:.secondaryLabelColor)
    let types = label("PDF    ·    EPUB    ·    Markdown    ·    Text    ·    Word    ·    Images",11,color:.secondaryLabelColor)
    var pick: (URL) -> Void = { _ in }
    var compare: (URL) -> Void = { _ in }
    private var entries = [RecentFile]()
    private var pins: [String] {
        get { UserDefaults.standard.stringArray(forKey:"pinnedFiles") ?? [] }
        set { UserDefaults.standard.set(newValue,forKey:"pinnedFiles") }
    }
    private var asList = UserDefaults.standard.bool(forKey:"listView")
    private var byName = UserDefaults.standard.bool(forKey:"sortByName")

    override init(frame:NSRect) {
        super.init(frame:frame)
        fill = .paper
        title.font = NSFont(name:"Baskerville",size:37)
        title.alignment = .left
        heading.font = .systemFont(ofSize:21,weight:.semibold)
        heading.alignment = .left
        open.primary = true
        open.attributedTitle = NSAttributedString(string:"Open File…     ⌘O",
            attributes:[.font:NSFont.systemFont(ofSize:13,weight:.medium),.foregroundColor:NSColor.paper])
        tour.attributedTitle = NSAttributedString(string:"Try a sample   →",
            attributes:[.foregroundColor:NSColor.secondaryLabelColor,.font:NSFont.systemFont(ofSize:12)])
        back.isHidden = true
        scroll.automaticallyAdjustsContentInsets = false
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = content
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self,selector:#selector(loadVisible),
            name:NSView.boundsDidChangeNotification,object:scroll.contentView)
        [back,mark,title,heading,grid,list,sort,open,tour,scroll,empty,types].forEach { addSubview($0) }
        grid.invoke = { [weak self] in self?.setList(false) }
        list.invoke = { [weak self] in self?.setList(true) }
        sort.invoke = { [weak self] in self?.showSort() }
    }
    required init?(coder:NSCoder) { fatalError() }

    private func setList(_ list:Bool) {
        asList = list
        UserDefaults.standard.set(list,forKey:"listView")
        needsLayout = true
        content.appear()
    }
    private func showSort() {
        let menu = NSMenu()
        for (title,name) in [("Last Opened",false),("Name",true)] {
            menu.option(title,checked:name == byName) { [weak self] in
                self?.byName = name
                UserDefaults.standard.set(name,forKey:"sortByName")
                self?.reload()
            }
        }
        menu.show(sort)
    }
    private func togglePin(_ url: URL) {
        if pins.contains(url.path) { pins.removeAll { $0 == url.path } }
        else { pins.insert(url.path,at:0) }
        reload()
        content.appear()
    }
    private func fileMenu(_ url: URL) -> NSMenu {
        let menu = NSMenu()
        menu.option("Open") { [weak self] in self?.pick(url) }
        if !back.isHidden { menu.option("Open Beside Current Tab") { [weak self] in self?.compare(url) } }
        menu.option(pins.contains(url.path) ? "Unpin" : "Pin to Top") { [weak self] in self?.togglePin(url) }
        menu.addItem(.separator())
        menu.option("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        return menu
    }

    func unload() {
        entries.forEach { $0.removeFromSuperview() }
        entries.removeAll()
    }
    func reload() {
        let urls = NSDocumentController.shared.recentDocumentURLs.filter {
            Importer.extensions.contains($0.pathExtension.lowercased()) && !$0.path.hasPrefix(Bundle.main.bundlePath)
        }
        display(urls)
    }
    func display(_ urls: [URL]) {
        unload()
        let pinned = pins
        var recent = urls.filter { !pinned.contains($0.path) }
        if byName { recent.sort { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending } }
        for url in pinned.map({ URL(fileURLWithPath:$0) }) + recent {
            let item = RecentFile(url:url,pinned:pinned.contains(url.path))
            item.open.invoke = { [weak self] in self?.pick(url) }
            item.open.context = { [weak self] in self?.fileMenu(url) ?? NSMenu() }
            item.pin.invoke = { [weak self] in self?.togglePin(url) }
            content.addSubview(item)
            entries.append(item)
        }
        needsLayout = true
        scroll.contentView.scroll(to:.zero)
    }

    @objc private func loadVisible() {
        let area = scroll.documentVisibleRect.insetBy(dx:0,dy:-80)
        for item in entries where item.frame.intersects(area) { item.loadThumbnail() }
    }

    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        guard w > 300, h > 200 else { return }
        let inset = max(34,((w-min(1120,w*0.89))/2).rounded())
        let right = w-inset
        let width = right-inset
        back.frame = NSRect(x:86,y:7,width:28,height:26)
        mark.frame = NSRect(x:inset-4,y:54,width:40,height:40)
        title.frame = NSRect(x:inset+45,y:52,width:110,height:47)
        open.frame = NSRect(x:right-145,y:55,width:145,height:36)
        tour.frame = NSRect(x:right-276,y:57,width:120,height:32)
        heading.frame = NSRect(x:inset-2,y:131,width:225,height:32)
        list.selected = asList
        grid.selected = !asList
        for (i,b) in [list,grid,sort].enumerated() {
            b.frame = NSRect(x:right-105+CGFloat(i)*36,y:128,width:32,height:31)
            b.isHidden = entries.isEmpty
        }
        scroll.frame = NSRect(x:inset,y:181,width:width,height:max(1,h-200))
        let columns = asList ? 1 : max(2,Int((width+24)/203))
        let gutter: CGFloat = 24
        let cellWidth = floor((width-gutter*CGFloat(columns-1))/CGFloat(columns))
        let cellHeight = asList ? CGFloat(60) : min(218,cellWidth*1.03)+52
        let step = cellHeight + (asList ? 5 : 21)
        let rows = (entries.count+columns-1)/columns
        content.frame = NSRect(x:0,y:0,width:width,height:max(scroll.contentSize.height,step*CGFloat(rows)))
        for (i,item) in entries.enumerated() {
            item.list = asList
            item.frame = NSRect(x:CGFloat(i%columns)*(cellWidth+gutter),y:CGFloat(i/columns)*step,
                                width:cellWidth,height:cellHeight)
        }
        empty.isHidden = !entries.isEmpty
        types.isHidden = !entries.isEmpty
        empty.frame = NSRect(x:inset,y:h*0.55,width:width,height:22)
        types.frame = NSRect(x:inset,y:h*0.55+32,width:width,height:18)
        scroll.isHidden = entries.isEmpty
        loadVisible()
    }
}
