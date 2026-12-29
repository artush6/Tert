# Tert: rules for coding agents

Tert is a native macOS document reader (Swift, AppKit, PDFKit). It opens PDFs and converts text, rich text, LaTeX, EPUB and images into PDFs on the fly, with tabs, splits of up to six panes, drag and drop, a side bar with contents and thumbnails, and a library of every document you opened. No required third-party dependencies, no backend. It goes online only for the daily look for a new version and, for people who agreed, anonymous usage and crash reports. LaTeX previews can use a locally installed pdfLaTeX.

This file holds the rules for anyone, human or agent, changing the code. `CLAUDE.md` only imports it. The explanations live in `Docs/`:

| Read | When you need to know |
|---|---|
| [Docs/ARCHITECTURE.md](Docs/ARCHITECTURE.md) | How the app is put together: window, reader, panes, chrome, settings, threads, build |
| [Docs/CODEBASE_MAP.md](Docs/CODEBASE_MAP.md) | Which file does what, and recipes for common changes |
| [Docs/DATA_FLOW.md](Docs/DATA_FLOW.md) | What happens when a file opens, and everything Tert stores |
| [Docs/RELEASING.md](Docs/RELEASING.md) | How a new version gets to people, and how to notarize it |
| [Docs/DECISIONS.md](Docs/DECISIONS.md) | Why things are the way they are, and what not to undo lightly |

## Write Swift the owner can change alone

- Before editing, locate the owner of the behavior and read its callers and tests. State the behavior to preserve. Keep unrelated work and formatting out of the diff.
- Use familiar Swift and concrete types. Write names that tell a reader what a value means, including units where ambiguous. Prefer `availableHeight`, `pageIndex` and `activeSide` to single letters.
- Keep one-line conditions and ternaries when the choices are clear at a glance. Expand them only when the reader has to trace several branches to understand the result.
- Split dense math into meaningful intermediate values. A simple `min(horizontalScale, verticalScale)` reads well. When nested `min` and `max` calls mix page geometry, division safeguards and zoom limits, name those steps separately.
- Use guards for early exits. Show normal failure paths instead of force-unwrapping input.
- Keep dimensions close to the feature that owns them. Name repeated values and explain unusual offsets. Use the existing palette, motion helpers, controls and system fonts. Preserve the document's own typography.
- Separate a calculation from AppKit when it can be tested with plain inputs. For an example, follow `Pane.fitPage()` into `ZoomCalculator.fitPage(header:gap:)`. Avoid a new abstraction for each line.
- Aim for functions with one purpose, often 10–30 lines. Split by responsibility when a reader would have to hold several concerns in mind. Keep simple code together. Write brief comments about **why** an invariant, workaround or tradeoff matters.
- Keep layout and scrolling cheap. Reuse controls and PDF views, avoid blocking the main thread with file reads, and avoid scheduling another layout for every resize event.

### Examples to follow in a diff

**Fit Page.** Preserve the largest permitted zoom that fits the whole page or spread. This old line made the reader work out the page dimensions, available space and zoom limits all at once.

```swift
fitScale = max(0.01, min(12, min((bounds.width - count * gap - 2) / (max(1, box.width) * count),
                                 height / max(1, box.height))))
```

Use the steps in [ZoomCalculator.swift](Tert/Reader/ZoomCalculator.swift). Each name should answer a question you might ask while debugging.

```swift
let edgeAllowance: CGFloat = 2
let availableWidth = viewport.width - columns * gap - edgeAllowance
let availableHeight = viewport.height - header - gap - edgeAllowance

// PDFKit may report an empty page box while a document loads.
let spreadWidth = max(1, page.width) * columns
let pageHeight = max(1, page.height)
let horizontalScale = availableWidth / spreadWidth
let verticalScale = availableHeight / pageHeight
return limited(min(horizontalScale, verticalScale))
```

If a page fits across but gets cut off at the bottom, inspect `availableHeight` and `verticalScale` first. `limited` applies the same 1% and 1,200% bounds as the PDF view. Keep the two divisions together so the reader can compare them.

**A compact condition is fine.** Once the caller has checked that `key` is a zoom shortcut (`+`, `=`, `-` or `0`), this is a reasonable way to map it to a zoom command.

```swift
zoom(key == "0" ? 0 : (key == "-" ? -1 : 1))
```

If each branch grows its own checks or side effects, use a `switch` so each action is easy to follow. Leave clear existing code alone.

**Other common decisions.** Use these as patterns when editing the surrounding code.

| Situation | Avoid | Prefer |
|---|---|---|
| A single, obvious choice | A new helper just to choose width or height | `let length = split.isVertical ? first.width : first.height` |
| The active tab might be missing | `let current = tab!` | `guard let tab else { return }` when the command has nothing to act on. For a failed file open, tell the user what went wrong. |
| A button needs padding | `contentWidth + 20` in layout and a separate `10` in drawing | Set `groupButton.titleInset = 10` once. Size the button with `contentWidth + 2 * groupButton.titleInset`. |
| A comment should explain a choice | `// Subtract the header` | `// The bottom bar floats over the page, so only the header reduces the available height.` |

For a similar change, read the [worked examples and checks](Docs/REVIEW.md) before choosing a helper or changing a test.

## Before handing back a change

1. Reproduce fixes with a focused regression test where possible. Give refactors examples that preserve the existing behavior, including boundary values. Check old sessions for changes to saved state.
2. Run the tests below. For visible changes, launch a separate test copy using the bundled sample. Follow [Docs/REVIEW.md](Docs/REVIEW.md) for the applicable manual checks. Protect real documents, preferences and open sessions.
3. Review `git diff --check` and the changed files. Explain what changed in plain language, which files to read first, what passed, and anything unverified. Keep local work separate from publishing, merging or replacing an installed app unless requested.

## Commands

Run from the repository root. Xcode 26 or later (tested with 27.3). The app targets macOS 14.

| What | Command |
|---|---|
| Regenerate the Xcode project (after adding, moving or deleting files, or editing `project.yml`) | `xcodegen generate` |
| Build | `xcodebuild -project Tert.xcodeproj -scheme Tert -destination 'platform=macOS' build` |
| Test (XCTest, `Tests/`) | `xcodebuild -project Tert.xcodeproj -scheme Tert -destination 'platform=macOS' test` |
| Release build | `xcodebuild -project Tert.xcodeproj -scheme Tert -configuration Release -derivedDataPath DerivedData build` (app at `DerivedData/Build/Products/Release/Tert.app`) |
| Disk image (`Build/Tert.dmg`), and with `--publish` a GitHub release. Read [Docs/RELEASING.md](Docs/RELEASING.md) first | `Tools/release.sh` |
| Regenerate the app icon (overwrites `Panes.png` and `Panes-Dark.png` in `TertIcon.icon/Assets`) | `cat Tert/Brand/Emblem.swift Tools/Icon.swift > /tmp/icon.swift && swift /tmp/icon.swift` |
| Regenerate the sample PDF | `python3 Tools/guide.py` (needs ReportLab, e.g. from a venv: `python3 -m venv /tmp/rl && /tmp/rl/bin/pip install reportlab && /tmp/rl/bin/python Tools/guide.py`) |

`xcodebuild` prints CoreDevice and CoreSimulator plugin errors on some machines; they are harmless for a macOS build. There is no linter; the bar is a clean build with no new warnings and green tests.

## Layout

```
Tert/
  App/          Launch, menus and the windows (AppDelegate, App+Menus, ReaderWindow, ReaderWindows)
  Reader/       Reader controller, panes, HeaderLayout, LibraryControl, ZoomCalculator, page control, menus, input, chrome, files, session
  Tabs/         Tab, TabGroup, TabGroups (the list all windows share), GroupSession, tab strip, TabItem controls and menus
  Splits/       How a tab is divided into panes: the arrangement, split view, dividers, pane buttons, split menus
  Drop/         Dragging files, tabs and panes: the drag source, where a drop goes and the animated preview
  Sidebar/      The column left of the pages: contents or thumbnails
  Marks/        The lines at the right edge of the pages that open into a list of places to go
  Library/      The library: covers of recent, pinned and grouped-by-folder documents, find, and ReadingHistory (what was opened)
  Settings/     Preferences (every stored setting) and the Settings window
  Updates/      Looking for a new version on GitHub, and the row in Settings that offers it
  Usage/        Anonymous usage and crash reports, off until the person agrees: what is sent, and the question
  Import/       Turning files into PDFDocuments (Importer, EPUB, LaTeX) and finding their contents (outline or headings); no UI
  Design/       Shared look and feel: colors, motion, shape, floating shapes, buttons, panels, menus
  Brand/        The split-page mark (Emblem) and its header icon (Mark); also used to render the icon
  Resources/    Info.plist, the sample PDF, the icon (TertIcon.icon)
Tests/          Reader, library, headings, layout, controls, contents, zoom, reading position, split, drop, tab group, windows, icon, update, usage and LaTeX tests plus the EPUB fixture
Tools/          Icon renderer, sample-PDF generator, release script and the picture in its disk image (not part of the app)
Docs/           These docs and the README screenshot
CHANGELOG.md    What changed for users in each version
project.yml     XcodeGen spec; Tert.xcodeproj is generated from it and checked in
```

## Where new code goes

- **A new screen or panel** gets its own folder under `Tert/` (like `Library/`, `Sidebar/`).
- **New reader behavior** goes in a `Reader+<Concern>.swift` extension in `Reader/` (or `Tabs/` for tab behavior), not in `Reader.swift`, which is already near its size limit.
- **Split behavior** goes in `Splits/`. Work out the shape in `SplitArrangement` (plain values, tested without a window) and change tabs through `Reader+Splits.swift`.
- **Drop behavior** goes in `Drop/`. Where a drop lands is decided in `DropMap` (plain geometry). Don't register other views for file drags. Something new to drag uses `DragButton` and a case in `DropPayload`.
- **Anything about several windows** goes in `App/ReaderWindows.swift`. A `Reader` only knows its own window, and reaches others through `windows`.
- **A new setting**: add a property to `Settings/Preferences.swift`, a row in `Settings/SettingsWindowController.swift`, and react in `Reader/Reader+Preferences.swift`. Never read `UserDefaults` for a setting anywhere else.
- **A reusable control or visual primitive** goes in `Design/`. Feature-specific views stay in their feature folder.
- **Counting a feature**: a case in `Usage/UsageFeature.swift`, and `UsageReporter.shared.used(…)` where the feature starts. Never put a name, a path or text in an event.
- **A new file format** goes in `Import/` and must not touch AppKit views.

## File rules

- One main type per file, named after it. Extensions of a big type are `Type+Concern.swift`.
- Aim for under ~300 lines; past ~400, split by responsibility.
- `private` by default; widen only when another file needs it.
- Use SF Symbols for icons; check a name exists on macOS 14 or give a fallback (`Button.setIcon(_:fallback:)`).
- Every animation goes through `Design/Motion.swift` (`run`, `crossfade`, `appear`, `disappear`, `glide`, `transition`, `press`) so Reduce Motion is respected in one place. Pick one of its three durations by what happens: `hover`, `open` or `move`. Never write a number.
- One shape for everything you can press: `Design/Shape.swift` decides corners, and `Button` paints the fills. Don't set corner radii in a feature.
- Menus are Tert's own `MenuPanel`, opened with `toggleMenu(under:)` or `openMenu(at:)`. `NSMenu` is only for the menu bar (Docs/DECISIONS.md #28).
- Keep the screen quiet: icons without words in the header, names in tooltips, no explanatory text where the control is clear.
- Colors come from `Design/Palette.swift`; don't hard-code new grays.
- The look is flat and white: one `canvas` color behind everything, thin lines between areas, gray fills for what is selected. Don't add glass, blur or gray bars. Controls over the pages use `Design/Floating.swift`; see Docs/DECISIONS.md #22.
- The version is written once, in `project.yml` (`CFBundleShortVersionString`). Pushing a higher one to `main` tells every installed copy about it, so raise it only together with a release.
- After adding or moving files run `xcodegen generate`, or the new file is not compiled.
- Never rename persisted identifiers: the bundle id `local.artush.LeafReader`, the window autosave name `Leaf.Reader` and the UserDefaults keys still carry the app's old name on purpose (Docs/DECISIONS.md #10). Changing them wipes people's settings, pins, open tabs and recent files.

## Keeping the docs true

Update them in the same change as the code:

| You changed | Update |
|---|---|
| A folder, feature, file or command | This file (Layout, Commands, Where new code goes) and Docs/CODEBASE_MAP.md |
| Who owns what, threading, the build, window chrome | Docs/ARCHITECTURE.md |
| Anything stored (UserDefaults keys, session format) or how a file gets opened | Docs/DATA_FLOW.md |
| A choice someone could undo by mistake | Add an entry to Docs/DECISIONS.md. Never rewrite an old entry; mark it superseded |
| What a user sees or does (shortcuts, settings, formats) | README.md and an entry in CHANGELOG.md |

Write for a person who doesn't know the code: say what something does and why, in plain words, and name the file.
