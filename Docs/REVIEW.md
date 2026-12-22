# A small change to Tert

Start with the behavior you want to change. Find its owner in [the codebase map](CODEBASE_MAP.md). Read the relevant test and one caller. Keep the diff small enough to explain without having the rest of the app open.

## Example — changing Fit Page

1. Read `Pane.fitPage()` in `Tert/Reader/Pane.swift`. It gets the current page and visible area from PDFKit. It applies the result to the view.
2. Open `Tert/Reader/ZoomCalculator.swift`. The available width and height are measured in points. Divide each by the space the pages need at 100%. The smaller result is the largest zoom that still fits both ways.
3. Try a page 600 points wide and 1,000 high in an area 900 wide and 800 high. Width allows 150%, height allows 80%, so the page fits at **80%**. The first test in `Tests/ZoomCalculatorTests.swift` includes the header, gap and rounding allowance.
4. To change the spacing policy, adjust its named input or allowance and the matching expectation. Keep the limits in sync with PDFKit. Resize a real window and check a two-page spread as well.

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
| Floating tools | Split right and below. Select each pane by clicking its page. Try the page field, previous, next, zoom and fit. Only that pane should change. |
| Header | Resize down to the minimum width and back in both tab styles. Check icon spacing, split titles, close buttons and overflow. Try focus and full screen. Move between displays of different scales when available. |
| Groups | Group existing tabs, start empty, switch from Welcome, rename, move a tab and ungroup. Quit with a named group selected. Relaunch twice without opening every group. Check the original tabs and both split positions. |
| Saved state | Read a session from the previous version, try a missing document and disable automatic reopening. Use a disposable preferences suite in tests. |

Report which checks ran on screen, which were automated and which are still unverified.
