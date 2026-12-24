import Foundation

/// The ready-made layouts in the split menu. Splitting panes by hand can make others.
struct SplitPreset {
    let title: String
    let arrangement: SplitArrangement

    static let all: [SplitPreset] = [
        SplitPreset(title: "Two Columns", arrangement: .columns(2)),
        SplitPreset(title: "Two Rows", arrangement: .rows(2)),
        SplitPreset(title: "Three Columns", arrangement: .columns(3)),
        SplitPreset(title: "Three Rows", arrangement: .rows(3)),
        SplitPreset(title: "One Left, Two Right",
                    arrangement: .split(sideBySide: true, fraction: 0.5, first: .pane, second: .rows(2))),
        SplitPreset(title: "Two Left, One Right",
                    arrangement: .split(sideBySide: true, fraction: 0.5, first: .rows(2), second: .pane)),
        SplitPreset(title: "One Above, Two Below",
                    arrangement: .split(sideBySide: false, fraction: 0.5, first: .pane, second: .columns(2))),
        SplitPreset(title: "Grid of Four", arrangement: grid(columns: 2)),
        SplitPreset(title: "Grid of Six", arrangement: grid(columns: 3))
    ]

    /// Two rows, so the panes read left to right and then down.
    private static func grid(columns: Int) -> SplitArrangement {
        .split(sideBySide: false, fraction: 0.5, first: .columns(columns), second: .columns(columns))
    }
}
