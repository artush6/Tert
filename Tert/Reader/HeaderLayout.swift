import Foundation

/// Only the middle group stretches. Snap the two outside groups to the screen's pixel grid.
struct HeaderLayout {
    static let height: CGFloat = 52
    static let margin: CGFloat = 16
    static let padding: CGFloat = 6
    static let addWidth: CGFloat = 30
    static let gap: CGFloat = 2
    private static let buttonWidth: CGFloat = 32
    private static let groupGap: CGFloat = 10

    let navigation: CGRect
    let actions: CGRect
    let tabs: CGRect
    let stripRoom: CGFloat

    static func buttonFrame(at index: Int) -> CGRect {
        let start = padding + CGFloat(index) * buttonWidth
        return CGRect(x: start, y: 4, width: buttonWidth, height: 28)
    }

    init(width: CGFloat, leadingInset: CGFloat, backingScale: CGFloat) {
        func aligned(_ value: CGFloat) -> CGFloat {
            (value * backingScale).rounded() / backingScale
        }
        let navigationWidth = Self.buttonFrame(at: 2).maxX + Self.padding
        let actionsWidth = Self.buttonFrame(at: 3).maxX + Self.padding
        let trailingStart = aligned(width - Self.margin - actionsWidth)
        navigation = CGRect(x: aligned(leadingInset), y: 8, width: navigationWidth, height: 36)
        actions = CGRect(x: trailingStart, y: 8, width: actionsWidth, height: 36)
        let start = navigation.maxX + Self.groupGap
        let available = max(0, actions.minX - Self.groupGap - start)
        tabs = CGRect(x: start, y: 8, width: available, height: 36)
        let reserved = 2 * Self.padding + Self.gap + Self.addWidth
        stripRoom = max(0, available - reserved)
    }
}
