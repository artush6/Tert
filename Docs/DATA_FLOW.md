# Data flow

Tert reads files and never writes to them. Everything it keeps is in its own `UserDefaults` domain (`local.artush.LeafReader`, named after the app's old name and kept on purpose) or in macOS's recent-documents list.

## Opening a file

1. A file arrives from one of: the open panel (`Reader.choose`, ⌘O / ⇧⌘O), a drop anywhere on the window (`Drop/DropOverlay.swift`), Finder or the Dock (`App.application(_:open:)`), a recent file on the welcome screen, or the session restore at launch.
2. `Reader.open(_:placement:)` (`Reader/Reader+Files.swift`) receives the files and a `FilePlacement`. It bumps `busy` (spinner on) and moves to `Importer.queue`.
3. On that queue, if any tab already holds the same URL its `Book` is reused; otherwise `Importer.load(_:)` builds one (`Import/Importer.swift`):
   - PDF → `PDFDocument(url:)`.
   - Image → each frame drawn into a PDF page via ImageIO (long edge capped at 4096 px).
   - TXT / Markdown / RTF / DOC / DOCX / ODT → attributed string → paginated into a PDF with CoreText (24 MiB file limit).
   - LaTeX → `Import/LaTeX.swift` reads up to 24 MiB of source and runs local pdfLaTeX in a private temporary directory. The compiler can read common TeX inputs and figures under the main file’s folder. Tert loads the PDF into memory and removes the temporary directory after success or failure. If typesetting is unavailable, Tert paginates the source.
   - EPUB → spine order, XHTML to text (`Import/EPUB.swift`), then paginated (128 MiB archive limit).
4. Back on the main thread: a locked PDF asks for its password (`unlock`). Then the placement decides: a new tab (optionally at a given position in the strip), a new pane beside another one, or in place of a pane's document.
5. The URL is added to macOS's recent documents (`NSDocumentController.noteNewRecentDocumentURL`), except the bundled sample.
6. When several files arrive together, only the first uses the placement; the rest become tabs. They open one after another in the group that requested them, even if the user switches away while reading files.

The reader keeps converted documents in memory until the last view closes. Sessions and recents keep the original file path. Restoring a LaTeX tab rebuilds its preview unless the book is already open.

## Dragging files, tabs or panes

1. macOS calls `DropOverlay` when a drag enters the window. It reads the file URLs and keeps those `Importer.canOpen` accepts, or recognizes a pane dragged by its handle (pasteboard type `local.tert.pane`, holding only the pane's number) or a tab dragged by its title (`local.tert.tab`, holding an `id` that exists only while Tert runs).
2. On each movement `Reader.dropTarget(at:payload:)` works out what a drop would do there: over the tab strip a new tab between the nearest two, near a pane's side a split, in its middle a replacement, on the welcome screen a new tab.
3. Releasing files calls `open(_:placement:)`. Releasing a pane moves it, swaps it with the one below the pointer, or gives it its own tab. Releasing a tab calls `placeTab`, which takes the tab out of its old place, reading positions included, and adds it to the new one. Released outside every window, a tab or pane goes to `ReaderWindows.detach`, which opens a window for it. Files are read, never moved or changed.

## Switching tabs

`select(_:)` calls `save()`, which writes each visible pane's layout, page, point and zoom back into the old tab's `Position`s, then `render()`, which loads the new tab's positions into the reusable panes. The saved point is the one just below the header (`ReaderPDF.spot`). Nothing is written to disk.

## Switching groups

`Reader+Groups.swift` saves the visible positions, selects the destination group and renders its selected tab using the same panes. A group's first visit after launch calls `loadGroup` in `Reader+Session.swift`. Pending records survive a quit before loading completes. Moving a tab transfers the whole split. Ungrouping appends those tabs to the ordinary group.

## Changing a setting

Settings window control → `Preferences.<setting> = value` → written to `UserDefaults` → `Preferences.didChange` posted → `Reader.applyPreferences()` updates page gaps, thumbnail gaps and the tab strip, and the Settings window refreshes its controls. Appearance is applied at once via `NSApp.appearance`. The page-spacing and thumbnail-spacing menus in the reader write through the same `Preferences` properties.

## Quit and relaunch

- At quit, `App.applicationWillTerminate` calls `ReaderWindows.saveSession()`, which stores the open tabs of every window under `session` (whether or not restore is on, so turning it on later still has something to restore).
- At launch, Tert reads the names first. With automatic reopening enabled it loads just the selected group on `Importer.queue`. Without it, Welcome opens and named groups can still be selected. A legacy session becomes the ordinary group.
- Additional windows open behind the first one with their saved frames. With automatic reopening off they don't open, and their named groups join the first window.
- Closing a window while others are open discards its ordinary tabs, as closing them one by one would. Its named groups move to another window.
- Each group restores the selected tab, page, manual zoom or fit, layout, split shape and active side. Exact scroll points stay in memory only. Missing and locked documents are skipped. Their panes close and the remaining ones keep their own data. Finder opens run after loading the initial group.

## What is stored

### UserDefaults (`local.artush.LeafReader`)

| Key | Type | Written by | Meaning |
|---|---|---|---|
| `appearance` | String | `Preferences` | `light` (default since the Tert rename), `dark` or `system` |
| `restoreTabs` | Bool | `Preferences` | Reopen last session's tabs at launch (default on) |
| `tabBarStyle` | String | `Preferences` | `compact` (default) or `wide` |
| `defaultLayout` | String | `Preferences` | Layout for new tabs, stored as its display name (`ReadingLayout` raw value, e.g. `Vertical Scroll`, the default) |
| `pageGap` | Double | `Preferences` | Points between pages: 8, 24 (default) or 48 |
| `previewGap` | Double | `Preferences` | Points between thumbnails: 4, 14 (default) or 28 |
| `previewWidth` | Double | `Reader.swift` | Thumbnail sidebar width, set by dragging its edge or the size buttons |
| `pinnedFiles` | [String] | `Welcome.swift` | File paths pinned to the top of the welcome screen |
| `listView` | Bool | `Welcome.swift` | Welcome screen shows a list instead of a grid |
| `sortByName` | Bool | `Welcome.swift` | Welcome screen sorts by name instead of recency |
| `session` | Dictionary | `Reader+Session.swift` | Ordinary `tabs` and `selected`, named `groups` with their own name, tabs and selection, optional `currentGroup` name. `windows` lists the additional windows, each a dictionary with the same keys plus `frame` (AppKit's text form of the window's frame). Versions before 1.3.0 ignore `windows` and drop it when they save. Each tab stores `paths`, `pages`, `styles`, `zooms` per pane (up to six) plus `active` and `arrangement`, a nested dictionary with the split shape. `sideBySide` and `fraction` describe the outermost split. They are all that older versions wrote, are still read when `arrangement` is missing or doesn't match, and are still written so an older version can open the session. Missing or zero zoom means fit page. |
| `NSWindow Frame Leaf.Reader` | String | AppKit | Window size and position (`setFrameAutosaveName`) |

`ReadingLayout`, `TabBarStyle` and `AppearanceChoice` raw values are stored. `ReadingLayout`'s raw values are also its menu titles, so rewording a layout's title resets people's stored choice and drops it from restored sessions (see DECISIONS #6).

### Elsewhere

- **Recent files**: macOS's per-app recent documents (`NSDocumentController.shared.recentDocumentURLs`), cleared by File → Clear Recent Documents.
- **Caches**: page thumbnails in memory (`NSCache`, 16 MiB) and Quick Look previews managed by macOS. Nothing is cached on disk by Tert.
