# A small change to Tert

Start with the behavior you want to change. Find its owner in [the codebase map](CODEBASE_MAP.md). Read the relevant test and one caller. Keep the diff small enough to explain without having the rest of the app open.

## Trace a real Fit Page calculation

Start with [testTallPageFitsUnderHeader](../Tests/ZoomCalculatorTests.swift). It asks whether a 600 × 1,000 point page fits in a 1,002 × 866 point pane. The header takes 52 points, the page gap takes 12, and PDFKit gets one extra point on each edge for rounding.

| Question | Calculation | Result |
|---|---|---|
| How much width can the page use? | 1,002 − 12 − 2 | 988 points |
| How much height can it use? | 866 − 52 − 12 − 2 | 800 points |
| How far can we zoom before the sides get cut off? | 988 ÷ 600 | About 165% |
| How far can we zoom before the bottom gets cut off? | 800 ÷ 1,000 | 80% |

**The answer is 80%.** At that zoom the page measures 480 × 800 points. It uses all the available height. This is why [ZoomCalculator.swift](../Tert/Reader/ZoomCalculator.swift) takes the smaller scale.

**Try changing one thing.** Increase the header from 52 to 72 points with the same page and window. The available height falls to 780 points, so the scale should be 78%. To check that prediction in the existing test, add this assertion alongside the original one.

```swift
XCTAssertEqual(calculator.fitPage(header: 72, gap: 12), 0.78, accuracy: 0.0001)
```

[Pane.swift](../Tert/Reader/Pane.swift) reads the real view size and applies the scale to PDFKit. Keep the calculation in `ZoomCalculator` so this test can run without opening a window. Keep the original assertion when adding a case. Change an expected result only when the intended behavior changes.

## Make a split command readable

Imagine the left pane shows page 3 and the right pane shows page 12. The reader chooses **Keep Only Active Pane** while the right pane is active. The result should be one pane showing page 12.

This shorthand hides two assumptions. It assumes there is an open tab and that the requested side exists.

```swift
tab!.views = [tab!.views[i]]
```

Read [Reader+Splits.swift](../Tert/Splits/Reader+Splits.swift) to see how Tert handles this command.

```swift
func keepPane(_ side: Int) {
    guard let tab, tab.isSplit, tab.views.indices.contains(side) else { return }
    change { tab in
        tab.views = [tab.views[side]]
        tab.arrangement = .pane
        tab.active = 0
    }
}
```

`change` is the helper every split command uses. It calls `save()`, runs the edit, then calls `render()`.

- `guard let tab` means “continue only if there is a tab.” The remaining checks require a split and a valid pane. If any check fails, the command leaves the reader alone.
- `save()` copies the latest reading positions from the on-screen panes **before** any position is removed. Otherwise the saved right side could still say page 10.
- `tab.arrangement = .pane` says the tab is no longer divided. The number of panes in the arrangement must always match `views`.
- `tab.active = 0` selects the first and only remaining slot. Zero is the slot index. The document is still on page 12.
- `render()` displays that saved position. `addPane()` opens a second view of the current document. It cannot recover a discarded pane.

A good regression check verifies both the number of panes and the page that survived. Checking only `views.count == 1` would also pass if Tert kept the wrong side.

## Change a dimension in one place

Suppose the zoom badge should grow from 100 to 120 points wide. Here is the horizontal offset from the old layout, shown on its own.

```swift
let left = (bounds.midX - 50).rounded()
```

Changing only the width would push the badge center 10 points to the right. [Pane.layout()](../Tert/Reader/Pane.swift) now derives the offset from the same size it gives the badge.

```swift
let size = NSSize(width: 100, height: 48)
let left = (bounds.midX - size.width / 2).rounded()
let top = (visibleMid - size.height / 2).rounded()
badge.frame = NSRect(origin: NSPoint(x: left, y: top), size: size)
```

Change `width: 100` in this block and the centering follows automatically. The surrounding `override func layout()` means AppKit can call this method whenever the view needs arranging. Keep repeated work cheap. The header uses the same principle in [Reader+Layout.swift](../Tert/Reader/Reader+Layout.swift).

```swift
let resized = room != builtStripRoom
if resized { layoutTabItems(in: room, animated: false) }
```

A resize moves the existing buttons. Calling `updateTabs()` here would recreate them on each drag. [testWideTabFitsInSameLayoutPassAndKeepsItsButtons](../Tests/ReaderLayoutTests.swift) checks both the resulting width and whether the same buttons survived.

## Before review

- Read the diff as someone seeing the code for the first time. Can you point to the owner of each decision? Can you change a dimension in one place? Can you describe each calculation in one sentence?
- Keep the existing public behavior during cleanup. Make a separate test for any intentional change. Follow the [agent rules](../AGENTS.md) for generation, build, tests and documentation.
- Run the tests without touching the normal app session. For an isolated build from the repository root, use the commands below. The temporary configuration and build products stay in ignored directories.

```sh
mkdir -p Build
echo 'PRODUCT_BUNDLE_IDENTIFIER = local.tert.BranchQA.$(TARGET_NAME:rfc1034identifier)' > Build/QA.xcconfig
xcodebuild -project Tert.xcodeproj -scheme Tert -destination 'platform=macOS' \
  -derivedDataPath DerivedData/QA -xcconfig Build/QA.xcconfig test
open -n DerivedData/QA/Build/Products/Debug/Tert.app
```

## Manual checks by feature

| Change | Check in the sample document |
|---|---|
| Page control and marks | Split right and below. Select each pane by clicking its page; both should glide there. Point at the control and try the page field, previous, next, zoom and fit. Only that pane should change. Point at the marks and click one. Clicks beside them should reach the page. |
| Side bar | Use a document with a contents list and one without. Click a chapter, then scroll. Switch to thumbnails, drag the edge, close and reopen. Make the window narrower than 800 points and wide again. |
| Menus | Open each one: Layout, Split, groups, zoom, and right-click a tab, a pane handle and a cover. Use the arrow keys and Return. Close with Escape, a click outside and the same button. In focus mode the header should stay while a menu is open. |
| Animations | Enter and leave focus mode and full screen with the side bar open. Close a tab in the middle, close a pane, open and leave the library, open and close find. Everything should leave the way it came. Repeat with Reduce Motion on. |
| Library | Pin, find, switch to folders, remove a document, clear the list and relaunch. Try the dark appearance, a narrow and a tall window. |
| Headings | Open a PDF without an outline, such as one exported from a chat. The contents should appear shortly after the pages. |
| Splits | Build three and four panes from the split button, the pane buttons and the Window menu. Move a pane by its handle, swap two, drag and double-click a divider, close panes in the middle. The pages you were on should stay put. Quit and relaunch. |
| Drag and drop | From Finder, drop on the library, the tab strip, a page's middle and each of its sides, then in focus and full screen. Drop several files at once and an unsupported file. The preview should follow smoothly and disappear if you drag away or press Escape. |
| Tabs and windows | Drag a tab to a page's side, along the strip, to another window and outside. Try Escape halfway, a split tab, and the only tab of a window. A plain click must still select. Close one of two windows that has a named group. Quit with two windows and relaunch. |
| Header | Resize down to the minimum width and back in both tab styles. Check icon spacing, split titles, close buttons and overflow. Try focus and full screen. Move between displays of different scales when available. |
| Groups | Group existing tabs, start empty, switch from the library, rename, move a tab and ungroup. Open a second window: the same groups should be there, and choosing one that is open elsewhere should bring that window forward. Quit with a named group selected. Relaunch twice without opening every group. Check the original tabs and both split positions. |
| Saved state | Read a session from the previous version, try a missing document and disable automatic reopening. Use a disposable preferences suite in tests. |

Report which checks ran on screen, which were automated and which are still unverified.
