import Foundation

/// Where the header's parts go: buttons at both ends and the tabs in between.
/// Only the tabs stretch. The ends snap to the screen's pixel grid.
struct HeaderLayout {
    static let height: CGFloat = 52
    static let margin: CGFloat = 16
    static let controlHeight: CGFloat = 32
    static let iconWidth: CGFloat = 36
    static let gap: CGFloat = 4

    /// The side bar button and the library control.
    let navigation: CGRect
    let actions: CGRect
    let tabs: CGRect
    let stripRoom: CGFloat
    /// Inside `navigation`.
    let sideBarButton: CGRect
    let libraryControl: CGRect
    /// Layout, Split, Find and Focus, inside `actions`.
    let actionButtons: [CGRect]

    init(width: CGFloat, leadingInset: CGFloat, libraryWidth: CGFloat = 66, backingScale: CGFloat) {
        func aligned(_ value: CGFloat) -> CGFloat {
            (value * backingScale).rounded() / backingScale
        }
        func row(_ widths: [CGFloat]) -> [CGRect] {
            var start: CGFloat = 0
            return widths.map { width in
                defer { start += width + Self.gap }
                return CGRect(x: start, y: 0, width: width, height: Self.controlHeight)
            }
        }
        let top = (Self.height - Self.controlHeight) / 2
        func group(at start: CGFloat, width: CGFloat) -> CGRect {
            CGRect(x: start, y: top, width: width, height: Self.controlHeight)
        }
        let leading = row([Self.iconWidth, libraryWidth])
        sideBarButton = leading[0]
        libraryControl = leading[1]
        actionButtons = row(Array(repeating: Self.iconWidth, count: 4))
        let actionsWidth = actionButtons.last?.maxX ?? 0
        navigation = group(at: aligned(leadingInset), width: libraryControl.maxX)
        actions = group(at: aligned(width - Self.margin - actionsWidth), width: actionsWidth)
        let start = navigation.maxX + 10
        let available = max(0, actions.minX - 16 - start)
        tabs = group(at: start, width: available)
        stripRoom = max(0, available - Self.gap - Self.iconWidth)
    }
}
