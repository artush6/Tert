import AppKit

/// Grid or list: two symbols on a soft capsule with a knob that slides to the chosen one.
final class ViewToggle: Surface {
    var change: (Bool) -> Void = { _ in }
    private let knob = Panel()
    private let grid = Button("square.grid.2x2", "Grid View")
    private let list = Button("list.bullet", "List View")
    private(set) var isList = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        fill = .ink(0.05, 0.08)
        knob.radius = 11
        addSubview(knob)
        for b in [grid, list] {
            b.style = .clear
            b.setIcon(b === grid ? "square.grid.2x2" : "list.bullet", size: 12, weight: .medium)
            addSubview(b)
        }
        grid.invoke = { [weak self] in self?.set(false, animated: true); self?.change(false) }
        list.invoke = { [weak self] in self?.set(true, animated: true); self?.change(true) }
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(_ list: Bool, animated: Bool) {
        isList = list
        let target = knobFrame
        if animated { Motion.run(Motion.quick) { knob.animator().frame = target } } else { knob.frame = target }
        grid.contentTintColor = list ? .secondaryLabelColor : .ink
        self.list.contentTintColor = list ? .ink : .secondaryLabelColor
    }
    private var knobFrame: NSRect {
        let half = bounds.width / 2
        return NSRect(x: isList ? half : 2, y: 2, width: half - 2, height: bounds.height - 4)
    }
    override func layout() {
        super.layout()
        radius = bounds.height / 2
        let half = bounds.width / 2
        grid.frame = NSRect(x: 0, y: 0, width: half, height: bounds.height)
        list.frame = NSRect(x: half, y: 0, width: half, height: bounds.height)
        knob.frame = knobFrame
        knob.radius = (bounds.height - 4) / 2
    }
}
