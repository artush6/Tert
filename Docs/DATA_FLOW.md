# Data flow

Tert reads files and never writes to them. Everything it keeps is in its own `UserDefaults` domain (`local.artush.LeafReader`, named after the app's old name and kept on purpose).

## Opening a file

1. A file arrives from one of: the open panel (`Reader.choose`, ⌘O / ⇧⌘O), a drop anywhere on the window (`Drop/DropOverlay.swift`), Finder or the Dock (`App.application(_:open:)`), a cover in the library, or the session restore at launch.
2. `Reader.open(_:placement:)` (`Reader/Reader+Files.swift`) receives the files and a `FilePlacement`. It bumps `busy` (spinner on) and moves to `Importer.queue`.
3. On that queue, if any tab already holds the same URL its `Book` is reused; otherwise `Importer.load(_:)` builds one (`Import/Importer.swift`):
   - PDF → `PDFDocument(url:)`.
   - Image → each frame drawn into a PDF page via ImageIO (long edge capped at 4096 px).
   - TXT / Markdown / RTF / DOC / DOCX / ODT → attributed string → paginated into a PDF with CoreText (24 MiB file limit).
   - LaTeX → `Import/LaTeX.swift` reads up to 24 MiB of source and runs local pdfLaTeX in a private temporary directory. The compiler can read common TeX inputs and figures under the main file’s folder. Tert loads the PDF into memory and removes the temporary directory after success or failure. If typesetting is unavailable, Tert paginates the source.
   - EPUB → spine order, XHTML to text (`Import/EPUB.swift`), then paginated (128 MiB archive limit).
4. Back on the main thread: a locked PDF asks for its password (`unlock`). Then the placement decides: a new tab (optionally at a given position in the strip), a new pane beside another one, or in place of a pane's document.
5. The file goes to the top of `ReadingHistory` with the shape of its first page, except the bundled sample. It is also added to macOS's recent documents, which only the Dock menu uses.
6. When several files arrive together, only the first uses the placement; the rest become tabs. They open one after another in the group that requested them, even if the user switches away while reading files.

The reader keeps converted documents in memory until the last view closes. Sessions and recents keep the original file path. Restoring a LaTeX tab rebuilds its preview unless the book is already open.

## Dragging files, tabs or panes

1. macOS calls `DropOverlay` when a drag enters the window. It reads the file URLs and keeps those `Importer.canOpen` accepts, or recognizes a pane dragged by its handle (pasteboard type `local.tert.pane`, holding only the pane's number) or a tab dragged by its title (`local.tert.tab`, holding an `id` that exists only while Tert runs).
2. On each movement `Reader.dropTarget(at:payload:)` works out what a drop would do there: over the tab strip a new tab between the nearest two, near a pane's side a split, in its middle a replacement, in the library a new tab.
3. Releasing files calls `open(_:placement:)`. Releasing a pane moves it, swaps it with the one below the pointer, or gives it its own tab. Releasing a tab calls `placeTab`, which takes the tab out of its old place, reading positions included, and adds it to the new one. Released outside every window, a tab or pane goes to `ReaderWindows.detach`, which opens a window for it. Files are read, never moved or changed.

## Switching tabs

`select(_:)` calls `save()`, which writes each visible pane's layout, page, point and zoom back into the old tab's `Position`s, then `render()`, which loads the new tab's positions into the reusable panes. The saved point is the one just below the header (`ReaderPDF.spot`). Nothing is written to disk.

## The contents list

`Book` reads the PDF's outline when it loads (`Import/DocumentContents.swift`). Without one, `findContents()` copies the PDF in memory the first time the book is shown and `HeadingFinder` reads its text in the background (up to 600 pages). Lines larger than the body text and numbered titles become entries; running titles, formulas and paragraphs in large type don't. The result stays in memory with the book and `Book.contentsFound` tells the reader. Scans without a text layer have no headings, so the side bar shows thumbnails.

## The library

`Library.reload()` reads `ReadingHistory`, skips files that no longer exist (they stay in the list, in case a drive comes back) and asks `CoverPictures` for covers near the visible area. Pinning, removing and opening change the history, which posts `didChange`, and the library fills itself again. Removing a document or clearing the list never touches the file.

## Switching groups

`Reader+Groups.swift` saves the visible positions, selects the destination group and renders its selected tab using the same panes. A group's first visit after launch calls `loadGroup` in `Reader+Session.swift`. Pending records survive a quit before loading completes. Moving a tab transfers the whole split. Ungrouping appends those tabs to the ordinary group.

## Changing a setting

Settings window control → `Preferences.<setting> = value` → written to `UserDefaults` → `Preferences.didChange` posted → `Reader.applyPreferences()` updates page gaps, thumbnail gaps and the tab strip, and the Settings window refreshes its controls. Appearance is applied at once via `NSApp.appearance`. The page spacing in the Layout menu writes through the same `Preferences` property.

## Quit and relaunch

- At quit, `App.applicationWillTerminate` calls `ReaderWindows.saveSession()`, which stores the open tabs of every window under `session` (whether or not restore is on, so turning it on later still has something to restore).
- At launch, Tert reads the names first. With automatic reopening enabled it loads just the selected group on `Importer.queue`. Without it, the library opens and named groups can still be selected. A legacy session becomes the ordinary group.
- Additional windows open behind the first one with their saved frames. With automatic reopening off they don't open. Named groups don't depend on windows.
- Closing a window while others are open discards its ordinary tabs, as closing them one by one would. Named groups stay available in the others.
- Each group restores the selected tab, page, manual zoom or fit, layout, split shape and active side. Exact scroll points stay in memory only. Missing and locked documents are skipped. Their panes close and the remaining ones keep their own data. Finder opens run after loading the initial group.

## Looking for a new version

Eight seconds after launch and then every hour, `UpdateChecker.checkIfDue()` looks at the setting and the time of the last answer. Once a day it downloads one public file, `Tert/Resources/Info.plist` on `main`, from raw.githubusercontent.com. GitHub sees what any web server sees: the IP address, and `Tert/<version>` as the name of the app. No identifier and nothing about documents is sent. A higher version is stored and offered until it is installed. A failed check changes nothing that is stored and is tried again an hour later. **Download** opens `releases/latest/download/Tert.dmg` in the browser.

## Anonymous reports

Only if the person agreed. The code is in `Tert/Usage/`.

1. On the second launch `UsagePrompt` asks once: **Share** or **Don’t Share**. Until **Share** is chosen, nothing is sent. **Settings → General** changes the answer later.
2. `UsageReporter.start()` runs at launch and sends `app_used`. Each feature in `UsageFeature` sends `feature_used` (such as `split` or `library`). Each goes out at most once a day; one that didn't arrive is tried again the next time it's used.
3. macOS writes a crash report to `~/Library/Logs/DiagnosticReports` when an app crashes. Five seconds after the next launch, `CrashReport` picks the crashes of Tert that happened after the person agreed (by the time in the report) and whose file is newer than the last one sent, and sends the kind of crash and the names of the functions, as `$exception`. Libraries that come from neither Apple nor Tert are sent as "other library".
4. Turning sharing off stops everything that hasn't left yet, also in another open copy of Tert. A report already on its way can't be called back.
4. Every event also carries a random number for this copy of the app, the app's version and the macOS version. Documents, their names and folders, and searches are never sent. The events go to PostHog's servers in the EU, which are set not to keep the IP address.
5. Choosing not to share deletes the random number and what was remembered.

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
| `checkForUpdates` | Bool | `Preferences` | Look for a new version once a day (default on) |
| `sharesUsage` | Bool | `UsageReporter` | Share anonymous reports: yes or no. Missing until the person has answered |
| `launchedBefore` | Bool | `UsageReporter` | Whether this copy was opened before; the question waits for the second launch |
| `usageID` | String | `UsageReporter` | The random number sent with reports. New after every yes, deleted when sharing is turned off |
| `usageLastSent` | Dictionary | `UsageReporter` | The day each feature was last reported |
| `sharesUsageSince` | Date | `UsageReporter` | When the person last agreed; crashes from before it are never sent |
| `crashesSentUntil` | Date | `UsageReporter` | Date of the last crash file that was sent |
| `lastUpdateCheck` | Date | `UpdateChecker.swift` | When GitHub last answered |
| `latestVersion` | String | `UpdateChecker.swift` | The version it published then |
| `sidebarOpen` | Bool | `Preferences` | Whether the side bar was last open or closed by hand (default open). Used by new windows. Closing by itself in a narrow window doesn't change it |
| `previewWidth` | Double | `Reader.swift` | Side bar width, 206 to 420 points, set by dragging its edge. The name dates from when it only held thumbnails |
| `readingHistory` | [Dictionary] | `ReadingHistory.swift` | Opened documents, newest first, at most 300: `path` and, when known, `aspect` (width over height of the first page). Filled once from the macOS list, the last session and the pins when the key is missing |
| `pinnedFiles` | [String] | `ReadingHistory.swift` | Pinned file paths |
| `listView`, `sortByName` | Bool | nobody | Left by versions before the library. No longer read |
| `session` | Dictionary | `Reader+Session.swift` | Ordinary `tabs` and `selected`, named `groups` with their own name, tabs and selection, optional `currentGroup` name. All named groups are stored once, here. `windows` lists the additional windows, each a dictionary with `tabs`, `selected`, `currentGroup` and `frame` (AppKit's text form of the window's frame). Version 1.3.0 stored groups with each window; they are merged when read, and a repeated name gets a number. Versions before 1.3.0 ignore `windows` and drop it when they save. Each tab stores `paths`, `pages`, `styles`, `zooms` per pane (up to six) plus `active` and `arrangement`, a nested dictionary with the split shape. `sideBySide` and `fraction` describe the outermost split. They are all that older versions wrote, are still read when `arrangement` is missing or doesn't match, and are still written so an older version can open the session. Missing or zero zoom means fit page. |
| `NSWindow Frame Leaf.Reader` | String | AppKit | Window size and position (`setFrameAutosaveName`) |

`ReadingLayout`, `TabBarStyle` and `AppearanceChoice` raw values are stored. `ReadingLayout`'s raw values are also its menu titles, so rewording a layout's title resets people's stored choice and drops it from restored sessions (see DECISIONS #6).

### Elsewhere

- **Recent files**: macOS keeps its own list per app. Tert adds to it for the Dock menu and read it once to fill the library. File → Clear Recent Documents clears both; pinned documents stay.
- **Caches**: page thumbnails (`NSCache`, 16 MiB) and up to 120 covers, both in memory. Nothing is cached on disk by Tert.
