# Tert

Tert (Armenian *թերթ*, "sheet, leaf of paper") is a minimalist document reader for macOS. Open a PDF twice, keep a reference page in one pane, and scroll through the rest in the other. Add more panes when two aren't enough, up to six. Each pane has its own layout, zoom and scroll position.

![Tert in its white theme, showing two pages of the same PDF side by side, with thumbnails in the side bar](Docs/reading.png)

Built with Swift, AppKit and PDFKit. Tert runs on macOS 14 or later and requires no additional software. Typesetting LaTeX uses an optional local TeX installation.

## Install

Tert runs on macOS 14 or later, on Apple silicon and Intel.

1. [Download Tert.dmg](https://github.com/artush6/Tert/releases/latest/download/Tert.dmg).
2. Open it and drag Tert into Applications.
3. Open Tert and choose **Help → First Pages** for a sample.

Tert isn't notarized yet. The first time you open it, macOS may say it can't verify the app: open **System Settings → Privacy & Security** and choose **Open Anyway**. You only do this once.

Tert looks for a new version once a day by reading the version number in this repository. Nothing about you or your documents is sent, and nothing installs by itself. When there is a new version, a small button appears at the top right. It opens Settings, where you can download it. Quit Tert, open the new disk image and drag it into Applications. Your settings, tabs and library stay. To stop the checks, turn off **Settings → Updates → Check once a day**.

## Build from source

Clone the repository on a Mac with Xcode 26 or later. The project was tested with Xcode 27.3.

```sh
git clone https://github.com/artush6/Tert.git
cd Tert
open Tert.xcodeproj
```

Select the **Tert** scheme and **My Mac**, then press **⌘R**. Choose **Help → First Pages** and press **⌘D** to open the same document in both panes.

## Reading

Drop files into the window, press ⌘O, or pick a document in the library. **Help → First Pages** opens a four-page sample.

The **library** keeps every document you open, by its cover. Click the two-page mark at the top left or press ⌘N to get there, and Escape to go back. Choose **Recent**, **Pinned** or **Folders** at the top, or press ⌘F to find a document by name. Pin one with the bookmark on its cover. Right-click a cover to open it beside your last tab, show it in Finder or remove it from the library. **File → Clear Recent Documents** clears the list and keeps what is pinned. Your files are never touched.

| Action | Shortcut |
| --- | --- |
| Library / return to open tabs | ⌘N / Esc |
| Open files in tabs | ⌘O |
| Open another file in a split | ⇧⌘O |
| Split the current document or keep the active pane | ⌘D |
| Switch to the next pane | Control ` |
| Show or hide the side bar | ⌥⌘1 |
| Settings | ⌘, |
| Find / next / previous | ⌘F / ⌘G / ⇧⌘G |
| Jump to a page | ⌘L |
| Zoom in / out / fit page / fit width | ⌘+ / ⌘− / ⌘0 / ⌘9 |
| Next / previous tab | Control Tab / Control Shift Tab |
| Focus / full screen | ⇧⌘F / Control ⌘F |
| Close tab | ⌘W |
| New window / close window | ⇧⌘N / ⇧⌘W |

The **side bar** shows the document's contents. If the file has none, Tert looks for headings in the text, and shows thumbnails when there aren't any. Click a chapter or page to go there, and drag the right edge to resize it. In narrow windows the side bar closes by itself.

The **page control** in the corner shows the page and zoom. Point at it for the buttons, or click the page number to type one. The short **marks** at the right edge stand for the same contents as in the side bar, or for pages when a document has none. Point at them for a list with a picture of each page, and click to go there.

Click a pane or its title to target it. The active one has the dark title in the tab, and the page control and marks move to it. Each pane has its own scroll position, layout and zoom.

Right-click a tab title to show it beside the current document, duplicate it, move it to a group or a new window, or close the others. Scroll the tab strip or use the overflow menu when the bar fills up.

In focus mode or full screen, move the pointer to the top edge to bring back the top bar, or near the corner or right edge for the page control and marks. Escape exits focus. Animations follow the system's Reduce Motion setting.

The **Layout** button offers vertical scroll, horizontal scroll, single page, two pages, book with cover and continuous spreads. It also sets the space between pages. Click the zoom percentage to fit the page or its width.

## Splits

A tab can show up to six panes in any mix of rows and columns.

- **Split button** (top right): split right or below, open a file in a split, pick a ready-made layout such as three columns or a grid of four, make the sizes equal, or close panes. Its icon shows the current layout.
- **Pane buttons**: in a split, move the pointer over a pane to split it further or close it. Drag the first button to move the pane somewhere else, or onto another pane to swap them. Click it for more, such as moving the pane to its own tab.
- **Dividers**: drag to resize, double-click for equal sizes.
- **Window menu**: Split Right and Split Below add a pane next to the active one.
- **Tabs**: drag another tab onto the side of a page to show both. See below.

## Drag and drop

Drop files anywhere in the window. A preview shows where they will go before you let go.

| Drop on | Result |
| --- | --- |
| The tab bar | A new tab at that spot |
| The left, right, top or bottom of a pane | A new pane on that side |
| The middle of the page | A new tab |
| The middle of a pane in a split | Replaces that pane's document |
| The library | New tabs |

In focus mode and full screen, move to the top while dragging to reveal the tab bar. Several files dropped together open as tabs wherever they land. Once a tab has six panes, files can only replace a document or open as tabs.

### Dragging tabs

Tabs can be dragged by their titles.

| Drop on | Result |
| --- | --- |
| The tab bar | Moves the tab there |
| The side of a page | Joins the split on that side. A tab that is already split keeps its layout |
| The middle of a pane in a split | The two documents trade places |
| Another Tert window | Moves the tab to that window |
| Outside every window | Opens the tab in a new window |

Press Escape while dragging to cancel. A pane dragged out by its first button also opens in a new window.

## Windows

**File → New Window** (⇧⌘N) opens an empty window. **Window → Move Tab to New Window** does the same as dragging a tab out. Menu commands and files from Finder go to the window in front.

Each window has its own tabs. Tab groups are the same in every window. Closing a window closes its ordinary tabs and keeps the groups. When you quit, Tert remembers every window with its tabs, size and position.

## Tab groups

Click the group's name, or the arrow, next to the two-page mark. Start an empty group or put all current tabs into a new one. Pick a group to return to its last selected tab. If it is open in another window, that window comes forward. Right-click a title and choose **Move to Group** to move just that tab, including every pane of a split.

**Ungrouped** holds ordinary tabs. **Rename** changes a group's name. **Ungroup** returns its tabs to the ordinary list. Files stay untouched.

Tert saves groups locally when you quit. On launch it loads the selected group first and waits to open the others until you choose them. With automatic reopening off, Tert starts in the library and named groups remain available.

## Settings

Open **Tert → Settings…** (⌘,). Changes apply immediately and are kept between launches.

- **Appearance**: light (the default white theme), dark, or follow the system.
- **Reopen tabs from last time**: on by default. At launch Tert reopens the windows and tabs you had open when you quit, on the same pages, with the same layouts and splits. Files that were moved or deleted are skipped.
- **Share anonymous usage and crash reports**: off until you agree. See [Privacy](#privacy).
- **Tab bar**: *Compact* sizes each tab to its title; *Wide* lets the tabs share the whole bar.
- **Layout for new tabs**: the layout a newly opened document starts in.
- **Space between pages** and **Space between thumbnails**: narrow, regular or wide. The space between pages is under the Layout button as well.
- **Updates**: whether there is a new version, and **Check once a day**, on by default. See [Install](#install).

## Privacy

Your documents stay on your Mac, and there is no account. Tert goes online for two things: the daily look for a new version, and anonymous reports if you agree to them. Reports are off until you agree; if you haven't chosen in Settings, Tert asks once, on the second launch. They go to PostHog in the EU and say which features were used that day, the versions of Tert and macOS, and where in the code Tert crashed. They carry a random number that stays the same, not your name; it's deleted from your Mac when you turn reports off. Reports never contain documents, their names or what you search for. Change your answer in **Settings → General**.

## File support

- PDFs use PDFKit directly. Encrypted PDFs can prompt for a password. Scans require an existing text layer for search.
- TXT, basic Markdown, RTF, DOC, DOCX and ODT open as paginated text previews. Word and rich-text layout, tables, graphics and fonts can differ from their source.
- LaTeX (`.tex`) opens as typeset pages when MacTeX or BasicTeX provides pdfLaTeX. Open the main file and keep chapters and figures in its folder or subfolders. If the compiler is missing or the build fails, Tert shows the UTF-8 source in a monospaced font.
- DRM-free EPUB files use the book's spine order and XHTML text. Illustrations, custom CSS, DRM and fixed-layout books are outside this preview's scope.
- PNG, JPEG, HEIC, HEIF, WebP, GIF, BMP and TIFF use ImageIO. TIFF supports multiple pages. Animations display the first frame. Image previews have a 4096-pixel long-edge limit.
- To bound conversion work, regular text imports are limited to 24 MiB. EPUB files have a 128 MiB archive limit, 8 MiB per extracted entry and a 24 MB total chapter limit.

The interface and text generated from plain text, Markdown and EPUB use the macOS system font. PDFs retain their own fonts. The reader never overwrites source files. Imports are local. Tabs share a few reusable PDF views, with page positions saved in memory for inactive tabs. Separate files still consume memory. The thumbnail cache has a 16 MiB cost limit. Cache eviction is managed by macOS.

### LaTeX previews

Tert runs pdfLaTeX twice to resolve cross-references, allowing five seconds per pass. It works offline with shell escape disabled. Projects that require other engines, bibliography tools or extra packages may need to be built separately. In that case, open the resulting PDF in Tert.

Previews update when Tert loads the file. After editing a project, close all views of its main file and reopen it to see the changes.

## Development

The Xcode project is included. XcodeGen is only needed to regenerate it after changing `project.yml` or adding, moving or removing source files. Sources are organized by feature under `Tert/` (`Reader/`, `Sidebar/`, `Tabs/`, `Splits/`, `Drop/`, `Library/`, `Settings/`, `Import/`, `Design/` and so on). [AGENTS.md](AGENTS.md) has the rules for changing the code, and `Docs/` explains the architecture, where everything lives, what is stored and why things were decided. [CHANGELOG.md](CHANGELOG.md) lists what changed in each version.

The icon and sample are checked in. The icon is an Icon Composer bundle (`Tert/Resources/TertIcon.icon`) with a white main version and a dark version for the macOS dark icon style. To regenerate its two images, concatenate `Tert/Brand/Emblem.swift` and `Tools/Icon.swift` into one Swift script and run it from the project root. Run `python3 Tools/guide.py` with ReportLab installed to regenerate the sample.

```sh
xcodebuild -project Tert.xcodeproj -scheme Tert -destination 'platform=macOS' test
xcodebuild -project Tert.xcodeproj -scheme Tert -configuration Release -derivedDataPath DerivedData build
```

The build produces `DerivedData/Build/Products/Release/Tert.app`. The app uses local ad hoc signing for development.

## Contributing

Bug reports and pull requests are welcome. For rendering issues, include your macOS version, the file format and steps to reproduce the issue. Please use a sample document that is safe to share publicly.

## License

Tert is available under the [MIT License](LICENSE).
