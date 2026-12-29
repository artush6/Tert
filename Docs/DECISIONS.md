# Decisions

Why Tert (called Leaf until entry 10) is built the way it is. Numbered, newest last. Never rewrite an entry; if a decision changes, add a new one and mark the old one superseded.

Entries 1–3 describe choices made when the app was first built (by Codex, before these docs existed); their reasons are inferred from the code and README, not recorded at the time.

---

### 1. AppKit and PDFKit, no SwiftUI, no dependencies
*Inferred, original build.*
**Why:** PDFKit's `PDFView` is an AppKit view, and the reader needs fine control over it (insets, scrolling, two panes, swapping documents). Staying in AppKit avoids bridging. No dependencies keeps the app small and the build simple.
**Cost:** More hand-written layout and control code than SwiftUI would need.
**Reconsider if:** The settings or welcome screens grow into many forms, where SwiftUI hosted in AppKit would pay off.

### 2. Everything becomes a PDF
*Inferred, original build.*
**Why:** One rendering path. Text, rich text, EPUB and images are converted to a `PDFDocument` in `Importer`, so tabs, split, thumbnails, search and layouts work the same for every format.
**Cost:** Reflowable formats lose their original layout and styling; conversion costs time and memory for big files (hence the size limits).
**Reconsider if:** EPUB becomes a main use case; a real reflowable renderer would be better there.

### 3. Two reusable panes instead of a view per tab
*Inferred, original build.*
**Why:** A `PDFView` per tab is heavy. Tabs store positions (`Tab.views`), and the two `Pane`s are refilled on each switch (`save()` / `render()`).
**Cost:** Switching restores the page and point rather than an exact view state; anything new that lives in a pane must be saved into `Position` or it is lost on switch.
**Reconsider if:** Tab switching ever needs to preserve something PDFKit can't restore.

### 4. Feature folders inside one app target (2026-12-21)
**Why:** The original code was a flat `Leaf/` folder with large mixed files (`Controls.swift`, `Reader.swift`). It's now split by feature (`Reader/`, `Tabs/`, `Welcome/`, `Settings/`, ...) with shared visuals in `Design/`, following the owner's rules for every project. Moves were done with `git mv` so history follows. The folder is `Leaf/`, not `Sources/`, because XcodeGen already pointed there and renaming it gained nothing.
**Cost:** `xcodegen generate` is required after adding files. `Import/` is not a separate Swift package yet, so it isn't compiled in isolation from AppKit.
**Reconsider if:** Import logic needs to be shared (for example with a Quick Look extension); then move `Import/` into a local Swift package.

### 5. Glass header aligned with the traffic lights via an empty toolbar (2026-12-21)
*The glass is superseded by #22. The empty toolbar and the header position still apply.*
**Why:** The controls should sit on the same line as the window buttons, like Safari and Finder on macOS 26. An empty unified `NSToolbar` makes the title bar 52 pt tall, which places the traffic lights at the right height. The header itself is our own views (`HeaderBar` + `Glass` groups) so it can float over the pages, hide in focus mode, and animate. Testing confirmed clicks on our buttons still reach them.
**Cost:** It depends on AppKit's titlebar metrics; `Reader.barHeight` (52) must match. Full screen hides the toolbar to avoid an empty strip.
**Reconsider if:** A future macOS changes unified titlebar height, or moving to real `NSToolbarItem`s becomes worth losing the floating, hideable header.
**Don't undo by mistake:** Removing the "unused" toolbar misaligns the traffic lights.

### 6. One `Preferences` type for every setting (2026-12-21)
**Why:** Settings used to be read and written from `UserDefaults` in whichever view needed them, so a change made in one place didn't reach the others, and there was nowhere to add new ones. Now `Settings/Preferences.swift` owns keys and defaults and posts `didChange`; the reader and Settings window listen. The storage keys of older settings (`pageGap`, `previewGap`) were kept so existing users keep their values.
**Cost:** Stored values are enum raw values. `ReadingLayout`'s raw values double as display titles, so rewording one resets saved choices.
**Reconsider if:** Layout titles need localizing; then give `ReadingLayout` stable storage keys separate from titles (and migrate).

### 7. Two tab bar styles, compact by default (2026-12-21)
**Why:** The owner went back and forth between tabs sized to their titles and tabs filling the bar, and decided the user should choose (Settings → Tab Bar). Compact stays the default because it matched the first approved design.
**Cost:** Two code paths in `updateTabs()` / `placeHeader()`; wide mode rebuilds tabs when the window resizes.

### 8. Pages scroll under the glass header (2026-12-21)
*The glass is superseded by #22. The insets still apply.*
**Why:** A native-looking reader lets content pass under translucent chrome. Panes fill the window and get content insets (`applyInsets()`), and `ReaderPDF.go(to:)` corrects PDFKit ignoring those insets when jumping to a page.
**Cost:** The inset logic must be re-run whenever pane frames change (it's called from layout, split resize and animation completion). A jump in a non-vertical layout isn't nudged.

### 9. Session restore saved at quit, restored before Finder files (2026-12-21)
**Why:** "Reopen tabs from last time" is a common reader expectation. The session is saved at quit even when the option is off, so switching it on later works immediately. Files Finder hands over at launch open after restore so they end up selected, and a file already in the session is selected instead of duplicated.
**Cost:** A crash loses the session since the last quit. Scroll point and zoom are not restored, only the page.
**Reconsider if:** People rely on it heavily; save on every tab change instead and store point and zoom too.

### 10. Renamed Leaf → Tert, but persisted identifiers keep the old name (2026-12-21)
**Why:** The owner renamed the app Tert (Armenian *թերթ*, "sheet, leaf of paper"), which keeps the meaning of the old name while being distinctive. Everything a person sees says Tert: app and target names, menus, window title, welcome title, error text, the source folder (`Tert/`), the Xcode project and scheme, the icon bundle and the GitHub repository. Non-persisted identifiers (`Tert.PreferencesDidChange`, `Tert.Import`, `Tert.Window`) were renamed too.
**Kept on purpose:** the bundle id `local.artush.LeafReader` (and `.Tests`), the window autosave name `Leaf.Reader` and every UserDefaults key. The bundle id names the defaults domain where settings, pins, the open-tabs session and the welcome screen's recent files live, and macOS ties recent documents to it. Changing it would make the renamed app start empty.
**Cost:** The old name shows up in `defaults` commands and the app's container paths.
**Reconsider if:** The app is distributed under a real developer identity; then pick a new bundle id and write a one-time migration that copies the old domain's keys.
**Don't undo by mistake:** A search-and-replace of "Leaf" must skip `LeafReader` and `Leaf.Reader`.

### 11. Split-page icon, white by default with a dark variant (2026-12-21)
**Why:** Chosen by the owner from five directions (two pages, turned corner, split page, lettermark). Two tall solid panes show the app's signature feature, the split view, without an accent color, matching the monochrome UI. The default icon is white (off-white `#FBFAF8` background, two ink `#161617` panes) to match the white theme; the macOS dark icon style gets an ink background with two paper `#F3F1EC` panes. The prototype dimmed the right pane (an "inactive" pane); the owner tried a gray right pane and asked for both panes solid instead, which also reads more clearly at Dock size.
**How:** `TertIcon.icon/icon.json` uses `fill-specializations` and `image-name-specializations` with `"appearance": "dark"`. Verified by compiling with `actool` and reading the catalog with `assetutil`: these arrays are only honored when the plain `fill` and `image-name` keys are absent; with them present, the dark icon silently falls back to a system gradient and the light image.
**Cost:** Two images to regenerate instead of one; the tinted (accent-colored) icon style is derived automatically by macOS. With both panes equal, the mark no longer says which pane is active.

### 12. The white (light) theme is the default (2026-12-21)
**Why:** The owner wants Tert to look white out of the box, matching the icon. `Preferences.appearance` defaults to `light`; Settings still offers Light, Dark and System. People who already picked a value keep it, because only a missing key falls back to the default.
**Reconsider if:** Following the system becomes the expectation for readers again; switch the fallback in `Preferences.appearance` back to `.system`.

### 13. Reuse tab controls during resize (2026-12-22)

This supersedes the wide-tab rebuild described in #7. Queuing a rebuild during layout left tab widths stale and created extra controls while dragging. `Reader+TabStrip.swift` measures titles when building the strip and updates frames synchronously for both styles. The header's side groups use fixed button slots. Pane selection follows the AppKit hit target because floating tools overlap document frames.

### 14. Save named groups with the existing session (2026-12-22)

The ordinary tab list retains its original keys. Named groups add local records and reuse the reader's two panes. Restore each group on first access to keep startup work proportional to the active group. Visited groups retain their books until their tabs close. Ungrouping preserves tabs. Turning off automatic reopening still leaves explicitly named groups available from Welcome.

### 15. Treat LaTeX as an optional local conversion

`Import/LaTeX.swift` uses pdfLaTeX from MacTeX or BasicTeX so Tert can display equations, figures and cross-references without shipping a TeX distribution. The source preview keeps files readable when the tool or a package is missing.

Opening a file can also happen automatically during session restore. Even with shell escape disabled, TeX can read and write files. Keep the compiler inside the macOS sandbox, restrict project inputs, confine writes to a fresh temporary directory and bound each pass. If macOS cannot apply the profile, show source. Never retry without the sandbox.

### 16. Draw toolbar icons whole on displays that aren't Retina (2026-12-24)
**Why:** Icons were cropped when the window sat on a 1x monitor and whole again on a Retina one. `Button` overrides `draw(_:)`, which makes AppKit draw through the button's cell, and on a 1x window that path clips an SF Symbol to its smaller alignment rectangle. `InsetCell.drawImage` in `Design/Button.swift` now draws the full image itself.
**Don't undo by mistake:** The override looks redundant on a Retina display. `Tests/ButtonIconTests.swift` fakes a 1x window to show why it's there.

### 17. One click-through overlay receives every drag (2026-12-24)
**Why:** Drops only worked on parts of the window without a page. PDFKit's views register for file drags themselves, so they took the drop and did nothing with it. `DropOverlay` lies on top of everything and is the only drop handler. It returns nil from `hitTest`, which AppKit uses for clicks but not for finding a drag's destination, so it never blocks the pages.
**Cost:** It relies on that AppKit behavior. This replaces `Design/DropSurface.swift`.
**Reconsider if:** A macOS update makes drops land on the page again; then unregister the drag types on PDFKit's views.

### 18. Splits are a nested arrangement of up to six panes (2026-12-24)
**Why:** The owner asked for a third, fourth and further documents, divided differently. `NSSplitView` holds one row or column, so mixed layouts would need split views nested inside each other and rebuilt on each change. A small value type (`SplitArrangement`) describes any mix, can be tested without a window, and gives the menus, drops and session one shared language. Six is a limit of usefulness: beyond that, panes are too small to read in a normal window.
**How it behaves:** The split button now opens a menu of layouts. ⌘D still switches between one pane and two. Split Right and Split Below always add a pane; before, they turned an existing split. Layouts with fewer panes than are open aren't offered, because choosing one would have to close documents.
**Stored data:** The session gained an `arrangement` key. The old `sideBySide` and `fraction` keys are still read and written (Docs/DATA_FLOW.md).
**Don't undo by mistake:** Dropping the old keys breaks sessions saved by earlier versions and going back to one.

### 19. Save our own reading position, not PDFKit's (2026-12-24)
**Why:** Pages crept up about 20 points on every tab switch, and could end up under the header after a split. PDFKit's `currentDestination` measures from the bottom content inset and `go(to:)` from the top one, so saving with one and restoring with the other moves the page. Resizing the window moved the page as well. `ReaderPDF.spot` records the point just below the header and `restore(_:)` puts it back there.
**Don't undo by mistake:** Going back to `currentDestination` looks simpler and brings the drift back. `Tests/ReadingPositionTests.swift` covers it.

### 20. Each window has its own reader (2026-12-24)
*Named groups no longer belong to a window, see #26. The rest still applies.*
**Why:** The owner wanted to drag a tab out into a new window. Tert was built around one `Reader`, which holds tabs, groups, panes and controls. Giving every window its own keeps that code as it was. `ReaderWindows` is the only place that knows about several of them.
**How it behaves:** Named groups belong to a window. Closing one of several windows moves its named groups to another, since people name groups to keep them, and closes its ordinary tabs like a browser does. A window whose last tab was dragged elsewhere closes. Dragging out the only tab moves the window, because a new one would look the same.
**Stored data:** The first window keeps the original top-level session keys, so older versions still open it. The others are in `windows`.
**Cost:** Two windows can hold groups with the same name until one closes; the moved group then gets a number.
**Reconsider if:** People expect one list of groups across windows. Then move groups out of `Reader` into `ReaderWindows`.

### 21. Dropping a tab never closes a document (2026-12-24)
**Why:** Dropping a file on a pane in a split replaces its document, which can be reopened. Dropping a tab there trades places instead, because a tab carries its reading position and replacing would lose one of the two. For the same reason a split tab can't be dropped on the middle of a pane, and the middle of a tab's own window does nothing.

### 22. One flat white surface instead of Liquid Glass (2026-12-27)
*The page shadow is back on, see #32.*
**Why:** The owner wanted Tert calmer and closer to Notion than to a system app, with one solid white background and no gray areas. The header, side bar and space around the pages share `NSColor.canvas`. Thin lines separate them. Selection is a soft gray fill, never an outline: the owner compared both and chose the fill. This supersedes the glass in #5 and #8.
**How it behaves:** White pages on a white background need an edge, so `ReaderPDF` draws a thin line around each one. PDFKit's own page shadow is off because it left a gray haze. In a split, the dark title in the tab and the place of the page control show which pane is active, so panes have no outline.
**Cost:** Tert no longer picks up changes Apple makes to its materials.
**Don't undo by mistake:** Turning `pageShadowsEnabled` back on brings the haze back.

### 23. The page control and marks open under the pointer (2026-12-27)
*The waiting time is now `Motion.patience`, see #29.*
**Why:** The owner liked a very small page and zoom display but missed the buttons. It now shows only the numbers and opens to the left when the pointer reaches it. The marks at the right edge do the same for moving through the document. The owner asked for the right side, away from the side bar.
**How it behaves:** One control and one set of marks serve the whole window and move to the active pane, so there is no doubt which document they act on. Closing waits 0.4 seconds so overshooting the edge doesn't cost the buttons.
**Cost:** The buttons aren't visible until you point at them. The same commands are in the menu bar with shortcuts.
**Don't undo by mistake:** Both views keep their open size while closed. Resizing them on hover would move the tracking area under the pointer and make them flicker. Their `hitTest` lets clicks through to the page.

### 24. The side bar makes room and starts with the contents (2026-12-27)
**Why:** In long documents chapter titles say more than small pictures of pages. The side bar therefore opens with the contents and falls back to thumbnails for documents without any. It sits beside the pages, because a floating one covered them.
**How it behaves:** It is open by default and remembers being closed. Below 800 points of window width it closes by itself, since the pages would get too small, without changing what is remembered.
**Stored data:** A new key, `sidebarOpen`. The width keeps its old key, `previewWidth`, so people don't lose theirs.

### 25. Layout and Split open panels inside the window (2026-12-27)
*Right-click menus are no longer `NSMenu`s, and arrow keys work, see #28.*
**Why:** The list of layout names was easy to get lost in. The panels show each choice as a drawing and stay open while you try layouts, which `NSMenu` can't do well. Right-click menus remain `NSMenu`s, where people expect the system's behavior.
**Cost:** `MenuPanel` is our own code, and arrow keys don't move through it. Splitting and fitting are in the menu bar as well.
**Reconsider if:** People need full keyboard control of the panels.

### 26. One list of tab groups for every window (2026-12-27)
**Why:** The owner expected a group made in one window to be there in the others. This is the case #20 said to reconsider.
**How it behaves:** `ReaderWindows` owns the list. A group is open in one window at a time; choosing it in another brings the first forward. Two windows showing the same tabs would fight over the reading positions.
**Stored data:** Groups are saved once, at the top level of the session. Groups that 1.3.0 stored with each window are merged when read.
**Cost:** Version 1.3.0 can still open the session, but finds all groups in its first window.

### 27. Tert keeps its own reading history (2026-12-27)
**Why:** The welcome screen showed the recent-documents list that macOS keeps, and it came back empty for the owner. We think macOS drops it when the ad hoc signed app is replaced by a new build, but haven't proven it. A list in our own settings doesn't depend on that.
**How it behaves:** The first launch fills it from the macOS list, the last session and the pins, once. Clearing it stores an empty list, so it isn't filled again. Missing files are hidden, not removed, because a drive may only be disconnected.
**Cost:** Paths, not bookmarks: a file that was moved disappears until it is opened again, as with sessions.
**Reconsider if:** People lose track of moved files. Then store bookmarks beside the paths.

### 28. Every menu inside the window is our own (2026-12-27)
**Why:** System menus looked foreign next to the flat panels. One kind of menu also means one way to open, close and move through it, and a group's name can be typed right there instead of in a dialog.
**How it behaves:** `MenuPanel` handles arrow keys, Return, Escape, scrolling and screen readers' labels. The menu bar stays the system's.
**Cost:** A menu can't reach outside its window, so long ones scroll. System extras such as Services don't appear.
**Reconsider if:** People miss system items in the right-click menus.

### 29. One curve, three durations, and a way out for everything (2026-12-27)
**Why:** Animations had grown a dozen durations and some things vanished without one. The owner called it a major flaw. Now `hover`, `open` and `move` are chosen by what happens on screen, and closing mirrors opening.
**Don't undo by mistake:** `glide` and `crossfade` animate the picture, not the frame. A layout pass in the middle of a frame animation would otherwise cut it short.

### 30. Headings are found in the text when a PDF has no outline (2026-12-27)
**Why:** PDFs exported by chat assistants, browsers and many course sheets have headings but no outline, so the side bar offered only thumbnails and the marks said “Page 1, Page 2”.
**How it behaves:** A line counts when it is clearly larger than the body text, or when it is a numbered title such as “Exercise 3”. Titles repeated on many pages are left out. It runs once per document in the background.
**Cost:** It is a guess. Headings that differ only by being bold are missed, and unusual layouts can give odd entries. An outline in the file always wins.
**Reconsider if:** Wrong entries turn up often. Add the case to `HeadingFinderTests` first.

### 31. No words in the header, and the library in the same frame (2026-12-27)
**Why:** The owner wants the app dead simple, without noise. Layout and Split lost their labels; the names show when you point at a button. The mark and the arrow beside it became one control, since both answer “where am I”. The library stays below the header so the tabs keep their place.
**What went:** The list view, sorting by name, the large title and the sample link of the welcome screen. Find and folders cover the same needs. The sample is in the Help menu.
**Cost:** New people have to point at an icon to learn its name.

### 32. The paper has a soft shadow on the white canvas (2026-12-27)
**Why:** With only a thin line, white pages were hard to tell from the white background. The owner compared four slightly gray or warm backgrounds and chose to keep everything pure white and add just a shadow. It is PDFKit's own (`pageShadowsEnabled`), which #22 had turned off as a haze. Measured on white, it is faint and ends about 40 points from the page.
**How it behaves:** The thin edge stays. Covers in the library have a matching shadow, so paper looks the same everywhere. In the dark appearance the shadow hardly shows, and the white paper stands out by itself.
**Alternative:** A tighter shadow of our own on each page view looked heavier between pages and depends on PDFKit's private view structure.

### 33. The marks list the same contents as the side bar (2026-12-27)
**Why:** The marks used to have their own rule: at most 20 rows, and a page for each row when there were more chapters than that. A 23-page collection with 24 chapters showed every heading in the side bar and only “Page 1, Page 2” at the right edge. Two lists of the same document that disagree look broken.
**How it behaves:** Contents always win over pages, and sections are indented on both sides. A list taller than the pane scrolls instead of dropping rows. Pages only appear in documents without contents. Both lists mark the same current entry.
**Cost:** A short document with a few chapters no longer gets a mark for each page. The thumbnails and the page control still reach every page.
**Limit:** Above 40 entries (`PageStops.maximum`) the closed lines would run together, so the deepest levels are left out first, and then some chapters. The side bar still lists everything.
**Don't undo by mistake:** Rows must not track the pointer themselves. A row that moves or scrolls away can miss that the pointer left, and two rows stay highlighted.

### 34. The marks take their color from what is behind them (2026-12-27)
**Why:** In the dark appearance the lines are light gray, for the dark canvas. Pages stay white, so on a wide page the lines sat on white paper with a dark ring around each one. The owner found that ugly and liked the light version.
**How it behaves:** Where a closed line lies on a page it has the colors of the light appearance, with a little white around it to stay readable on text. Beside the page it has the colors of the current appearance. A line across the edge of a page changes color exactly there. The open list has its own card and doesn't change.
**Limit:** Paper counts as white. On a page with a dark background the lines keep their white ring, as they do in the light appearance. Reading the page's real colors would mean sampling pixels while scrolling.

### 35. Rounder panes in the icon and the header mark (2026-12-27)
**Why:** The controls became capsules with round corners (`Design/Shape.swift`), and the icon still had the nearly square panes of #11. The owner asked for an icon that matches. The corner radius in `drawEmblem` went from 6.5 to 16, in a box of 100. Everything else in #11 still holds: two equal solid panes, the same colors, a light and a dark version.
**Alternatives:** Seven versions were compared at Dock, Finder and header size. Full capsules look like a pause button. Round outer corners with tight inner ones look like a coffee bean when small.
**Don't undo by mistake:** The radius is a share of the mark, not points, so it doesn't follow `Shape.cornerLimit`. After changing it, run the icon command in AGENTS.md, or the app icon and the header mark will differ.

### 36. Updates are offered, never installed (2026-12-29)
**Why:** The owner wanted the same as in Pasteds: no update server, no framework such as Sparkle, no signing key to look after, and nothing that runs code from the internet. Tert reads one public file, `Tert/Resources/Info.plist` on `main`, and the person downloads the disk image as they did the first time.
**How it behaves:** The version used to be in two places that disagreed (`MARKETING_VERSION` said 1.3.0, Info.plist 1.1). It is now written once, under `info` in `project.yml`, and XcodeGen puts it in Info.plist. The app uses that file as it is, because Xcode drops the version from it when it generates one. `UpdateTests` checks that both agree.
**Different from Pasteds:** An offer survives a failed check. The header shows an icon without words (#31), and nothing when there is no update.
**Cost:** Pushing a higher version to `main` announces it, also when there is no download yet. People have to replace the app by hand.
**Don't undo by mistake:** Info.plist must stay at that path on `main`, and the disk image must be called `Tert.dmg`, or installed copies stop finding updates.
**Reconsider if:** The app is notarized and people want updates to install by themselves.

### 37. Released before it is notarized (2026-12-29)
**Why:** Notarization needs a paid Apple Developer account. `Tools/release.sh` signs and notarizes as soon as both variables in RELEASING.md are set, and refuses when only one is.
**Cost:** People have to choose Open Anyway once, and some will stop there.
**Kept:** The bundle id from #10. Notarization accepts it, and changing it needs the migration described there.
**Reconsider if:** There is an account. Then remove the explanation from the README and the website.

### 38. Anonymous reports, only for people who agree (2026-12-29)
**Why:** The owner had no way of knowing which features are used, or that Tert had crashed on someone's Mac. The code and the README promised no analytics, so it had to be the person's choice.
**What it means:** The question comes on the second launch, when someone has decided to keep the app. Each feature counts once a day, which answers "how many use it" with as little data as possible. The error message of a crash is left out, because it can quote someone's data.
**When it counts:** The answer counts from the moment it's given. `UsageReporter` checks it again right before sending, and a crash is dated by when it happened, so nothing from before a yes or after a no is sent. Library names from other makers are left out, because they can say something about the person.
**No PostHog SDK:** It would be a dependency that also records screens and collects more than this. Sending one event is a small web request.
**The key in the code is public.** It can send events, not read them.
**Cost:** Only people who agree are counted, so the numbers are too low and not a fair sample. Crashes arrive one launch late, and names of functions are missing where the build strips them.
**Kept in step:** `UsageReporter` and `CrashReport` are nearly the same in Pasteds, Tert and Stashed. A fix in one belongs in the others.
**Don't undo by mistake:** Off is the default. Turning it on without asking would break the promise in the README.
**Reconsider if:** Almost nobody agrees, or PostHog stops being free at this size.
