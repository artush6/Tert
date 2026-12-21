# Decisions

Why Leaf is built the way it is. Numbered, newest last. Never rewrite an entry; if a decision changes, add a new one and mark the old one superseded.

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
