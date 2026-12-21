import AppKit

/// A row of text choices on a soft capsule, with a knob that slides to the chosen one.
final class Segments: Surface {
    var change: (Int) -> Void = { _ in }
    private(set) var index = 0
    private let knob = Panel()
    private let buttons: [Button]
    private var ready = false

    init(_ titles: [String]) {
        buttons = titles.map { Button(nil, $0) }
        super.init(frame: .zero)
        fill = .ink(0.05, 0.08)
        addSubview(knob)
        for (i, b) in buttons.enumerated() {
            b.style = .clear
            b.bounces = false
            b.invoke = { [weak self] in
                guard let self, self.index != i else { return }
                self.select(i, animated: true)
                self.change(i)
            }
            addSubview(b)
        }
        select(0, animated: false)
    }
    required init?(coder: NSCoder) { fatalError() }

    func select(_ i: Int, animated: Bool) {
        let i = max(0, min(buttons.count - 1, i))
        // Settings refreshes after every change; don't cut a running slide short.
        if ready && i == index { return }
        ready = true
        index = i
        for (n, b) in buttons.enumerated() {
            b.setTitle(b.toolTip ?? "", size: 12, weight: .medium, color: n == index ? .ink : .secondaryLabelColor)
            b.setAccessibilityValue(n == index)
        }
        let target = knobFrame
        if animated { Motion.run(Motion.quick) { knob.animator().frame = target } } else { knob.frame = target }
    }
    private var knobFrame: NSRect {
        guard !buttons.isEmpty, bounds.width > 0 else { return .zero }
        let w = bounds.width / CGFloat(buttons.count)
        return NSRect(x: CGFloat(index) * w + 2, y: 2, width: w - 4, height: bounds.height - 4)
    }
    override func layout() {
        super.layout()
        radius = bounds.height / 2
        let w = bounds.width / CGFloat(max(1, buttons.count))
        for (i, b) in buttons.enumerated() { b.frame = NSRect(x: CGFloat(i) * w, y: 0, width: w, height: bounds.height) }
        knob.frame = knobFrame
        knob.radius = (bounds.height - 4) / 2
    }
}
