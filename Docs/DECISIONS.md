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
