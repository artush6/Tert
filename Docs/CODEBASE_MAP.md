# Codebase map

Where each piece of Tert lives. Paths are under `Tert/` unless they start elsewhere.

## Every file

### App/
| File | What it does |
|---|---|
| `main.swift` | Starts `NSApplication` with the `App` delegate |
| `AppDelegate.swift` | `App`: opens the first window, applies the appearance, restores the session, routes Finder opens, saves the session at quit |
| `ReaderWindow.swift` | One window and its reader: hidden title, empty unified toolbar for the 52 pt title bar, remembered frame, full-screen and display changes |
| `ReaderWindows.swift` | All open windows: which one is in front, new and closed windows, the tab groups they share, moving a tab out into its own window, saving and restoring everything |
| `App+Menus.swift` | The whole menu bar, including Settings… (⌘,) |

### Reader/
| File | What it does |
|---|---|
| `Reader.swift` | The window's controller: view ownership, `sync()` |
| `Reader+Controls.swift` | Set up the header, zoom and find buttons |
| `Reader+PageTools.swift` | Page control and page marks: setup, place on the active pane, hover in focus mode, follow the current page |
| `Reader+Menus.swift` | Open, refill, turn to a second page, place and close Tert's own menus; arrow keys and Return in them |
| `Reader+Library.swift` | Show and leave the library, and the menu of a document in it |
| `LibraryControl.swift` | The mark and the tab group's name as one capsule in the header |
| `PageControl.swift` | Page number and zoom in the corner. Opens under the pointer to show the buttons |
| `PageControlLayout.swift` | The control's frames, open and closed. No views |
| `Reader+Input.swift` | Window keyboard shortcuts, hover and pane hit testing |
| `HeaderLayout.swift` | Header size, button slots and available strip width |
| `ZoomCalculator.swift` | Fit a page, spread or width without using a PDF view |
| `Reader+Layout.swift` | Every frame (`place()`, `placeHeader()`), when the side bar shows, content insets under the header, animated relayout |
| `Reader+Chrome.swift` | Side bar toggle, focus mode, how everything leaves and returns, hover reveal, find, zoom |
| `Reader+Files.swift` | Open panel, sample PDF, `open(_:placement:)`, password prompt |
| `FilePlacement.swift` | Where an opened file goes: a new tab, a new pane, or in place of a pane's document |
| `Reader+Session.swift` | Save the session and load groups as needed |
| `Reader+Preferences.swift` | `applyPreferences()`: reacts to Settings |
| `Pane.swift` | One part of the reader: PDF view, fit-to-page, page gap, zoom badge, hover buttons, and `readingPlace`, where reading continues. Keeps the page still while it is resized |
| `ReaderPDF.swift` | `PDFView` subclass: content insets, `go(to:)` fix, horizontal wheel scrolling, the thin edge around each page, and `spot` / `restore(_:)` for saving and returning to a reading position |
| `ReadingLayout.swift` | The six layouts, their PDFKit settings, column count, SF Symbol and short title |
| `ReadingLayoutIcon.swift` | Draws each layout for the Layout panel |
| `HeaderBar.swift` | Transparent header strip: drags the window, passes scrolls to the page |
| `ZoomBadge.swift` | The "125%" badge that pops up when zoom changes |

### Tabs/
| File | What it does |
|---|---|
| `Reader+TabMoves.swift` | What dropping a tab does: reorder, join a split, trade places with a pane, move between windows |
| `TabPreview.swift` | The pictures that follow the pointer while a tab is dragged |
| `Tab.swift` | `Position` (where a pane is in a document) and `Tab` (one to six positions, the split arrangement and the active pane) |
| `TabViewport.swift` | Clips and side-scrolls the tab strip, and fades tabs that don't fit |
| `Reader+Tabs.swift` | Select / render / close tabs |
| `Reader+TabMenus.swift` | The contents of the tab menu, the Layout menu and the zoom menu |
| `TabGroup.swift` | A set of tabs with a name, selection and optional pending session |
| `TabGroups.swift` | The named groups, one list for every window. Checks names and tells windows about changes |
| `GroupSession.swift` | Save and restore tabs, including legacy records |
| `Reader+Groups.swift` | Create, move to, switch, rename and ungroup |
| `Reader+GroupMenu.swift` | The group menu and the field for a group's name |
| `Reader+TabStrip.swift` | Arrange the tabs, slide the gray fill to the selected one, let closed tabs fade and the others close the gap |
| `TabItem.swift` | One tab in the strip: the titles of its panes and the close button that shows under the pointer |

### Splits/
| File | What it does |
|---|---|
| `SplitArrangement.swift` | How a tab is divided: a single pane, or two parts side by side or stacked, each of which can be divided again. Add, remove, even out. No AppKit |
| `SplitArrangement+Frames.swift` | Turns an arrangement and an area into pane frames and dividers, with a minimum pane size |
| `SplitArrangement+Record.swift` | Turns an arrangement into the form saved in the session, and back |
| `SplitEdge.swift` | Left, right, top, bottom: the side of a pane where a new one goes |
| `SplitPreset.swift` | The ready-made layouts in the split menu |
| `SplitIcon.swift` | Draws an arrangement as a small icon for the split button and its panel |
| `SplitView.swift` | Shows the panes and dividers of the current tab |
| `SplitDivider.swift` | The line between panes: drag to resize, double-click for equal sizes |
| `PaneControls.swift` | The buttons that appear over a pane in a split. The first is a `DragButton`: drag it to move the pane, click it for the pane's menu |
| `Reader+Splits.swift` | Add, close, move, swap and detach panes; ⌘D |
| `Reader+SplitMenus.swift` | The contents of the split button's panel |

### Drop/
| File | What it does |
|---|---|
| `DropMap.swift` | Decides from the pointer's position where a drop goes. Plain geometry, no AppKit views |
| `DragButton.swift` | A button that can also be dragged: tab titles and pane handles. Reports when it is let go outside every window |
| `DropPayload.swift` | What is being dragged: files, a tab, or one of the panes |
| `DropTarget.swift` | One possible landing place: placement, frame, corner radius and label |
| `DropOverlay.swift` | The invisible view on top of the window that receives every drag and animates the preview |
| `DropHighlight.swift` | The shape that glides between landing places |
| `DropHint.swift` | The label in the shape, such as “Split Right” |
| `Reader+Drop.swift` | Connects the overlay to the reader: tab strip, panes, library, and the labels |

### Sidebar/
| File | What it does |
|---|---|
| `Sidebar.swift` | The column left of the pages, with its Contents and Thumbnails switch |
| `ContentsList.swift` | The chapters, and which one is current |
| `ContentsRow.swift` | One chapter: title and page number |
| `Previews.swift` | The thumbnails: lazy cells and cache |
| `PageThumbnail.swift` | One thumbnail: page image, gray tile when current, page number |
| `Grip.swift` | The side bar's resize edge |

### Marks/
| File | What it does |
|---|---|
| `PageStops.swift` | Picks what gets a mark: the contents, or pages without them. No views |
| `PageMarks.swift` | The lines at the right edge: opening, closing, and which row is under the pointer |
| `MarkList.swift` | Places the rows, close together or as a list, and scrolls a long list |
| `MarkRow.swift` | One line, which becomes a row with page number and title |
| `PaperMark.swift` | The part of a closed line that lies on paper, always in the light colors |
| `PagePreview.swift` | The small picture of the page beside the list |

### Library/
| File | What it does |
|---|---|
| `Library.swift` | The library: Recent, Pinned and Folders, find, and filling the page with covers |
| `ReadingHistory.swift` | What was opened, newest first, and what is pinned. Stored by Tert. No views |
| `CoverLayout.swift` | Where the covers go. Plain geometry |
| `CoverPictures.swift` | Pictures of first pages, drawn in the background and kept in memory |
| `DocumentCard.swift` | One cover with name, folder and bookmark, and the soft shadow under it |
| `OpenCard.swift` | The dashed first place that opens a file |
| `SearchField.swift` | The magnifying glass that opens into a field |

### Settings/
| File | What it does |
|---|---|
| `Preferences.swift` | Every stored setting, with defaults; posts `didChange`. Also `AppearanceChoice` |
| `SettingsWindowController.swift` | The Settings window: General, Tab Bar, Reading and Updates sections |
| `SettingsGroup.swift` | A rounded panel of labelled rows |
| `Segments.swift` | A row of choices, words or pictures, with a knob that slides |
| `TabStyleCard.swift` | The clickable miniature of a tab bar style |
| `TabBarStyle.swift` | The `compact` / `wide` enum |

### Usage/

| File | What it does |
|---|---|
| `UsageReporter.swift` | Anonymous reports, off until the person agrees: when to send, what is in an event, and forgetting it all |
| `UsageFeature.swift` | The features that are counted |
| `CrashReport.swift` | Takes the kind of crash and the function names out of a macOS crash report, and nothing else |
| `UsagePrompt.swift` | The question on the second launch |

### Updates/
| File | What it does |
|---|---|
| `UpdateChecker.swift` | Asks GitHub for the published version once a day, remembers the answer, opens the download |
| `AppVersion.swift` | Compares versions by number and reads one from an Info.plist |
| `UpdateRow.swift` | The row in Settings: up to date, available, downloading or failed, with its buttons |
| `App+Updates.swift` | The command in the Tert menu |

### Import/ (no UI)
| File | What it does |
|---|---|
| `DocumentContents.swift` | Turns a PDF's outline into a flat list and finds the entry for a place on a page |
| `HeadingFinder.swift` | Finds headings in the text of a PDF without an outline, by size and by numbered titles such as “Exercise 3” |
| `Importer.swift` | `Book`, `Importer.load(_:)`, supported types, text pagination, image conversion, size limits |
| `LaTeX.swift` | Runs local pdfLaTeX in a sandbox or paginates the source if typesetting fails |
| `EPUB.swift` | Reads an EPUB's spine and XHTML into text |

### Design/ (shared look)
| File | What it does |
|---|---|
| `Palette.swift` | App colors (`canvas` behind everything, `floating`, `divider`, `outline`, `pageEdge`, `ink`, tab fills, hover/selected/pressed fills, drop fill and edge) |
| `Motion.swift` | The one curve and three durations, `Motion.run`, `crossfade`, `appear`, `disappear`, `glide`, `press`, `transition`; honors Reduce Motion |
| `Shape.swift` | The one shape: how round something is for its size, and painting its fill and edge |
| `Surface.swift` | Flipped, layer-backed base view with fill, radius and border that can fade to other colors |
| `Panel.swift` | Solid rounded panel with an outline and optional shadow (menu panels, settings groups) |
| `Floating.swift` | The flat shape for controls over the pages: solid, outlined, small shadow |
| `MenuPanel.swift` | Tert's menu: rows, drawings, headings, lines and a text field, stacked top to bottom. Scrolls when it is long, and works with arrow keys |
| `MenuField.swift` | The text field in it, for naming a group |
| `MenuRow.swift` | One command in it, with an optional icon and a note such as the shortcut |
| `MenuTile.swift` | One choice in it shown as a drawing, with or without a title |
| `Button.swift` | The app's button: hover, pressed and selected fills, icon with an optional label, right-click, SF Symbol icons drawn whole on every display, press bounce |
| `Command.swift` | Closure-based items for the menu bar |
| `Label.swift` | `label(_:_:weight:color:)` helper |
| `EdgeFade.swift` | Solid behind the header, fading at its lower edge |
| `Geometry.swift` | `NSRect.inset(_:_:)` that never returns a null rect |

### Brand/, Resources/, Tests/, Tools/
| File | What it does |
|---|---|
| `Brand/Emblem.swift` | `drawEmblem(color:)`: the split-page mark, two solid tall panes in a 100 × 100 box (used by `Mark` and by the icon tool) |
| `Brand/Mark.swift` | The mark as the library button's icon |
| `Resources/Info.plist` | Base Info.plist; XcodeGen merges `project.yml` properties into it |
| `Resources/First Pages.pdf` | The sample opened by Help → First Pages and "Try a sample" |
| `Resources/TertIcon.icon` | The app icon (Icon Composer): white by default, ink in the dark icon style |
| `Docs/REVIEW.md` | Worked Swift examples for zoom, split panes and layout, plus manual checks |
| `Tests/ReaderLayoutTests.swift` | Resizing, symbol stability, split controls and display scale |
| `Tests/ReaderControlsTests.swift` | Side bar, page control, page marks, Layout and Split panels, focus mode |
| `Tests/PageControlLayoutTests.swift` | The page control's frames, open and closed |
| `Tests/PageMarksTests.swift` | The marks match the side bar, scroll, highlight one row, and change color on paper |
| `Tests/DocumentContentsTests.swift` | Reading an outline, the current chapter and choosing the marks |
| `Tests/ReadingPositionTests.swift` | The page stays put when tabs reload, panes split, dividers move and the window resizes |
| `Tests/ButtonIconTests.swift` | Icons aren't cropped on displays that aren't Retina |
| `Tests/SplitArrangementTests.swift` | Adding, removing, measuring and saving split shapes |
| `Tests/DropMapTests.swift` | Which part of the window means which placement |
| `Tests/TabDragTests.swift` | Dragging tabs within a window, between windows and out of them |
| `Tests/ReaderWindowsTests.swift` | Closing, saving and restoring several windows |
| `Tests/ReaderDropTests.swift` | Dropping files and panes on a real reader, using the fake drag in `StubDrag.swift` |
| `Tests/TabGroupTests.swift` | Groups, split state, lazy restoration and migration |
| `Tests/ZoomCalculatorTests.swift` | Page, width and spread calculations |
| `Tests/LaTeXTests.swift` | Source fallback and size limits, plus project isolation and rendering when pdfLaTeX is installed |
| `Tests/TertTests.swift` | Split and restore, two files and the library, floating controls, imports, EPUB order |
| `Tests/UpdateTests.swift` | Comparing versions, what stays on offer, and that the published version is the app's own. No network |
| `Tests/UsageTests.swift` | What is taken from a crash report, and that nothing is sent before a yes or after a no. No network |
| `Tests/LibraryTests.swift` | The reading history, cover layout, pins, folders and find |
| `Tests/HeadingFinderTests.swift` | Which lines count as headings, and which don't |
| `Tools/Icon.swift` | Renders the icon's two layer images (`Panes.png`, `Panes-Dark.png`) from the emblem; the icon's pane colors live here |
| `Tools/guide.py` | Generates the sample PDF (ReportLab) |
| `Tools/release.sh` | Builds, signs and packs the disk image, and publishes it with `--publish` |
| `Tools/InstallerBackground.swift` | The picture behind the icons in the disk image |

## Recipes

**Add a setting.** Add a property to `Preferences` with a key and default, calling `changed()` in the setter. Add a row in `SettingsWindowController` (`SettingsGroup.addRow`) and refresh it in its `refresh()`. Make the app react in `Reader+Preferences.applyPreferences()` (or read the value where it's needed at creation time). Add the key to Docs/DATA_FLOW.md.

**Publish a version.** Follow [RELEASING.md](RELEASING.md).

**Add a toolbar button.** Create the `Button` in `Reader.swift` with an SF Symbol and a tooltip that names the shortcut, add it to `navGroup` or `viewGroup` in `setUpHeader()` (`Reader+Controls.swift`) and give it a slot in `HeaderLayout.swift`. `placeHeader()` (`Reader+Layout.swift`) puts the button there.

**Add a command to a menu.** Every menu has a `fill…` function that adds its rows: `fillTabMenu`, `fillLayoutMenu` and `fillZoomMenu` (`Tabs/Reader+TabMenus.swift`), `fillSplitMenu` and `fillPaneMenu` (`Splits/Reader+SplitMenus.swift`), `fillGroupMenu` (`Tabs/Reader+GroupMenu.swift`) and `fillDocumentMenu` (`Reader/Reader+Library.swift`). A row closes the menu before it runs, unless it has `keepsOpen`.

**Change what counts as a heading.** Edit `Import/HeadingFinder.swift` and add an example to its tests. Its rules work on plain lines of text, so a test needs no PDF.

**Change which places get a mark.** Edit `Marks/PageStops.swift` and its tests in `Tests/DocumentContentsTests.swift`.

**Add a keyboard shortcut.** Prefer a menu item in `App+Menus.swift` (it shows in the menu bar). Only keys that menus can't express go in `Reader.handle(_:)`.

**Add a reading layout.** Add a case to `ReadingLayout` with its PDFKit display mode, columns and symbol. It appears in the layout menu and Settings automatically. Its raw value is stored in sessions and preferences, so never rename an existing case's raw value.

**Add a ready-made split.** Add a `SplitPreset` to `SplitPreset.all`. The split panel, its icon and its selected tile follow. Keep it to six panes (`SplitArrangement.maximumPanes`).

**Change where drops land.** Edit the zone sizes in `Drop/DropMap.swift` and its tests. The label for each place is in `Reader+Drop.swift`, the movement in `DropOverlay.swift`.

**Support a new file type.** Extend `Importer.extensions` and `Importer.load(_:)` to produce a `PDFDocument`, add the UTI to `CFBundleDocumentTypes` in `project.yml`, regenerate, and add a case to `testImports`.

**Change animation feel.** Edit the curve and the three durations in `Design/Motion.swift`; everything uses them. `hover` is for color and small fades, `open` for things that open or slide to a neighbor, `move` for large areas.

**Change a color.** Edit `Design/Palette.swift`; it has light and dark values side by side.

**Change the icon.** Edit `drawEmblem` in `Brand/Emblem.swift` (the shape) or the pane colors in `Tools/Icon.swift`, rerun the icon command in AGENTS.md, then rebuild. Background colors per appearance are in `Resources/TertIcon.icon/icon.json`. The header's `Mark` uses the same drawing, so it changes with the icon.
