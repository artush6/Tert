# Data flow

Tert reads files and never writes to them. Everything it keeps is in its own `UserDefaults` domain (`local.artush.LeafReader`, named after the app's old name and kept on purpose) or in macOS's recent-documents list.

## Opening a file

1. A file arrives from one of: the open panel (`Reader.choose`, ⌘O / ⇧⌘O), a drop on the window (`Design/DropSurface.swift`), Finder or the Dock (`App.application(_:open:)`), a recent file on the welcome screen, or the session restore at launch.
2. `Reader.open(_:beside:replace:)` (`Reader/Reader+Files.swift`) bumps `busy` (spinner on) and moves to `Importer.queue`.
3. On that queue, if any tab already holds the same URL its `Book` is reused; otherwise `Importer.load(_:)` builds one (`Import/Importer.swift`):
   - PDF → `PDFDocument(url:)`.
   - Image → each frame drawn into a PDF page via ImageIO (long edge capped at 4096 px).
   - TXT / Markdown / RTF / DOC / DOCX / ODT → attributed string → paginated into a PDF with CoreText (24 MiB file limit).
   - EPUB → spine order, XHTML to text (`Import/EPUB.swift`), then paginated (128 MiB archive limit).
4. Back on the main thread: a locked PDF asks for its password (`unlock`). Then the book becomes a new tab, the other side of the current tab (`beside`), or replaces one side (`replace`).
5. The URL is added to macOS's recent documents (`NSDocumentController.noteNewRecentDocumentURL`), except the bundled sample.
6. Several files open one after another, each through the same steps.

Converted documents live only in memory; closing the tab drops them.

## Switching tabs

`select(_:)` calls `save()`, which writes each visible pane's layout, page, point and zoom back into the old tab's `Position`s, then `render()`, which loads the new tab's positions into the two reusable panes. Nothing is written to disk.

## Changing a setting

Settings window control → `Preferences.<setting> = value` → written to `UserDefaults` → `Preferences.didChange` posted → `Reader.applyPreferences()` updates page gaps, thumbnail gaps and the tab strip, and the Settings window refreshes its controls. Appearance is applied at once via `NSApp.appearance`. The page-spacing and thumbnail-spacing menus in the reader write through the same `Preferences` properties.

## Quit and relaunch

- At quit, `App.applicationWillTerminate` calls `Reader.saveSession()`, which stores the open tabs under `session` (whether or not restore is on, so turning it on later still has something to restore).
- At launch, if "Reopen tabs from last time" is on, `Reader.restoreSession(then:)` reloads each file on `Importer.queue`. Files that are gone or need a password are skipped silently. Pages and layouts come back, as do the split shape and the selected tab; scroll point and zoom do not (each pane refits). Files passed in by Finder at launch open after that; one already restored is selected instead of opened twice.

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
| `session` | Dictionary | `Reader+Session.swift` | `{ tabs: [{ paths, pages, styles, active, sideBySide, fraction }], selected }`; `paths`, `pages`, `styles` have one entry per side |
| `NSWindow Frame Leaf.Reader` | String | AppKit | Window size and position (`setFrameAutosaveName`) |

`ReadingLayout`, `TabBarStyle` and `AppearanceChoice` raw values are stored. `ReadingLayout`'s raw values are also its menu titles, so rewording a layout's title resets people's stored choice and drops it from restored sessions (see DECISIONS #6).

### Elsewhere

- **Recent files**: macOS's per-app recent documents (`NSDocumentController.shared.recentDocumentURLs`), cleared by File → Clear Recent Documents.
- **Caches**: page thumbnails in memory (`NSCache`, 16 MiB) and Quick Look previews managed by macOS. Nothing is cached on disk by Tert.
