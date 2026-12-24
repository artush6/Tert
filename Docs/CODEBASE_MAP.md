# Codebase map

Where each piece of Tert lives. Paths are under `Tert/` unless they start elsewhere.

## Every file

### App/
| File | What it does |
|---|---|
| `main.swift` | Starts `NSApplication` with the `App` delegate |
| `AppDelegate.swift` | `App`: opens the first window, applies the appearance, restores the session, routes Finder opens, saves the session at quit |
| `ReaderWindow.swift` | One window and its reader: hidden title, empty unified toolbar for the 52 pt title bar, remembered frame, full-screen and display changes |
| `ReaderWindows.swift` | All open windows: which one is in front, new and closed windows, moving a tab out into its own window, saving and restoring them |
| `App+Menus.swift` | The whole menu bar, including Settings… (⌘,) |

### Reader/
| File | What it does |
|---|---|
| `Reader.swift` | The window's controller: view ownership, `sync()` |
| `Reader+Controls.swift` | Set up the header, page controls, zoom and find buttons |
| `Reader+Input.swift` | Window keyboard shortcuts, hover and pane hit testing |
| `HeaderLayout.swift` | Header size, button slots and available strip width |
| `ZoomCalculator.swift` | Fit a page, spread or width without using a PDF view |
| `Reader+Layout.swift` | Every frame (`place()`, `placeHeader()`), content insets under the glass, animated relayout |
| `Reader+Chrome.swift` | Thumbnails toggle, focus mode, hover reveal, find, zoom |
| `Reader+Files.swift` | Open panel, sample PDF, `open(_:placement:)`, password prompt |
| `FilePlacement.swift` | Where an opened file goes: a new tab, a new pane, or in place of a pane's document |
| `Reader+Session.swift` | Save the session and load groups as needed |
| `Reader+Preferences.swift` | `applyPreferences()`: reacts to Settings |
| `Pane.swift` | One part of the reader: PDF view, fit-to-page, page gap, zoom badge, active outline, hover buttons. Keeps the page still while it is resized |
| `ReaderPDF.swift` | `PDFView` subclass: content insets, `go(to:)` fix, horizontal wheel scrolling, and `spot` / `restore(_:)` for saving and returning to a reading position |
| `ReadingLayout.swift` | The six layouts, their PDFKit settings, column count and SF Symbol |
| `HeaderBar.swift` | Transparent header strip: drags the window, passes scrolls to the page |
| `ZoomBadge.swift` | The glass "125%" badge that pops up when zoom changes |

### Tabs/
| File | What it does |
|---|---|
| `Reader+TabMoves.swift` | What dropping a tab does: reorder, join a split, trade places with a pane, move between windows |
| `TabPreview.swift` | The pictures that follow the pointer while a tab is dragged |
| `Tab.swift` | `Position` (where a pane is in a document) and `Tab` (one to six positions, the split arrangement and the active pane) |
| `TabViewport.swift` | Clips and side-scrolls the tab strip |
| `Reader+Tabs.swift` | Select / render / close tabs, tab and layout menus |
| `TabGroup.swift` | A set of tabs with a name, selection and optional pending session |
| `GroupSession.swift` | Save and restore tabs, including legacy records |
| `Reader+Groups.swift` | Menus for creating, moving, switching, renaming and ungrouping |
| `Reader+TabStrip.swift` | Arrange the titles and selection marker |
| `TabItem.swift` | The titles of a tab's panes, with their close and menu buttons |

### Splits/
| File | What it does |
|---|---|
| `SplitArrangement.swift` | How a tab is divided: a single pane, or two parts side by side or stacked, each of which can be divided again. Add, remove, even out. No AppKit |
| `SplitArrangement+Frames.swift` | Turns an arrangement and an area into pane frames and dividers, with a minimum pane size |
| `SplitArrangement+Record.swift` | Turns an arrangement into the form saved in the session, and back |
| `SplitEdge.swift` | Left, right, top, bottom: the side of a pane where a new one goes |
| `SplitPreset.swift` | The ready-made layouts in the split menu |
| `SplitIcon.swift` | Draws an arrangement as a small icon for the split button and its menu |
| `SplitView.swift` | Shows the panes and dividers of the current tab |
| `SplitDivider.swift` | The line between panes: drag to resize, double-click for equal sizes |
| `PaneControls.swift` | The buttons that appear over a pane in a split. The first is a `DragButton`: drag it to move the pane, click it for the pane's menu |
| `Reader+Splits.swift` | Add, close, move, swap and detach panes; ⌘D |
| `Reader+SplitMenus.swift` | The split button's menu and each pane's menu |

### Drop/
| File | What it does |
|---|---|
| `DropMap.swift` | Decides from the pointer's position where a drop goes. Plain geometry, no AppKit views |
| `DragButton.swift` | A button that can also be dragged: tab titles and pane handles. Reports when it is let go outside every window |
| `DropPayload.swift` | What is being dragged: files, a tab, or one of the panes |
| `DropTarget.swift` | One possible landing place: placement, frame, corner radius and label |
| `DropOverlay.swift` | The invisible view on top of the window that receives every drag and animates the preview |
| `DropHighlight.swift` | The shape that glides between landing places |
| `DropHint.swift` | The glass label in the shape, such as “Split Right” |
| `Reader+Drop.swift` | Connects the overlay to the reader: tab strip, panes, welcome screen, and the labels |

### Thumbnails/
| File | What it does |
|---|---|
| `Previews.swift` | The floating sidebar: lazy thumbnail cells, cache, size buttons, spacing menu |
| `PageThumbnail.swift` | One thumbnail cell: page image, shadow, current/hover ring, page number |
| `Grip.swift` | The sidebar's resize edge |

### Welcome/
| File | What it does |
|---|---|
| `Welcome.swift` | The welcome screen: title, Open File, sample link, recent files grid/list, sort menu, pins, staggered entrance |
| `RecentFile.swift` | One recent file card or row with a Quick Look preview and pin button |
| `ViewToggle.swift` | The grid/list switch |
| `DropZone.swift` | The empty state that invites dropping a file |

### Settings/
| File | What it does |
|---|---|
| `Preferences.swift` | Every stored setting, with defaults; posts `didChange`. Also `AppearanceChoice` |
| `SettingsWindowController.swift` | The Settings window: General, Tab Bar, Reading sections |
| `SettingsGroup.swift` | A rounded panel of labelled rows |
| `Segments.swift` | The sliding text segmented control |
| `TabStyleCard.swift` | The clickable miniature of a tab bar style |
| `TabBarStyle.swift` | The `compact` / `wide` enum |

### Import/ (no UI)
| File | What it does |
|---|---|
| `Importer.swift` | `Book`, `Importer.load(_:)`, supported types, text pagination, image conversion, size limits |
| `LaTeX.swift` | Runs local pdfLaTeX in a sandbox or paginates the source if typesetting fails |
| `EPUB.swift` | Reads an EPUB's spine and XHTML into text |

### Design/ (shared look)
| File | What it does |
|---|---|
| `Palette.swift` | App colors (`canvas`, `paper`, `panel`, `ink`, `hairline`, hover/selected/pressed fills, drop fill and edge) |
| `Motion.swift` | Durations, curve, `Motion.run`, `appear`, `grow`, `press`, `transition`; honors Reduce Motion |
| `Surface.swift` | Flipped, layer-backed base view with fill, radius and border |
| `Panel.swift` | Solid rounded panel with hairline and shadow (sidebar, settings groups) |
| `Glass.swift` | Liquid Glass with a blur fallback |
| `Button.swift` | The app's button: plain/primary/clear styles, hover/selected states, SF Symbol icons drawn whole on every display, press bounce |
| `Command.swift` | Closure-based `NSMenu` items |
| `Label.swift` | `label(_:_:weight:color:)` helper |
| `EdgeFade.swift` | Gradient under the header |
| `Geometry.swift` | `NSRect.inset(_:_:)` that never returns a null rect |

### Brand/, Resources/, Tests/, Tools/
| File | What it does |
|---|---|
| `Brand/Emblem.swift` | `drawEmblem(color:)`: the split-page mark, two solid tall panes in a 100 × 100 box (used by `Mark` and by the icon tool) |
| `Brand/Mark.swift` | The welcome screen's view of the mark, in `.ink` |
| `Resources/Info.plist` | Base Info.plist; XcodeGen merges `project.yml` properties into it |
| `Resources/First Pages.pdf` | The sample opened by Help → First Pages and "Try a sample" |
| `Resources/TertIcon.icon` | The app icon (Icon Composer): white by default, ink in the dark icon style |
| `Docs/REVIEW.md` | Worked Swift examples for zoom, split panes and layout, plus manual checks |
| `Tests/ReaderLayoutTests.swift` | Resizing, symbol stability, split controls and display scale |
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
| `Tests/TertTests.swift` | Split and restore, two files and welcome, floating controls, imports, EPUB order |
| `Tools/Icon.swift` | Renders the icon's two layer images (`Panes.png`, `Panes-Dark.png`) from the emblem; the icon's pane colors live here |
| `Tools/guide.py` | Generates the sample PDF (ReportLab) |

## Recipes

**Add a setting.** Add a property to `Preferences` with a key and default, calling `changed()` in the setter. Add a row in `SettingsWindowController` (`SettingsGroup.addRow`) and refresh it in its `refresh()`. Make the app react in `Reader+Preferences.applyPreferences()` (or read the value where it's needed at creation time). Add the key to Docs/DATA_FLOW.md.

**Add a toolbar button.** Create the `Button` in `Reader.swift` with an SF Symbol and a tooltip that names the shortcut, add it to `navGroup` or `viewGroup` in `setUpHeader()`, widen that group and place the button in `placeHeader()` (`Reader+Layout.swift`).

**Add a keyboard shortcut.** Prefer a menu item in `App+Menus.swift` (it shows in the menu bar). Only keys that menus can't express go in `Reader.handle(_:)`.

**Add a reading layout.** Add a case to `ReadingLayout` with its PDFKit display mode, columns and symbol. It appears in the layout menu and the Settings pop-up automatically. Its raw value is stored in sessions and preferences, so never rename an existing case's raw value.

**Add a ready-made split.** Add a `SplitPreset` to `SplitPreset.all`. The split menu, its icon and its checkmark follow. Keep it to six panes (`SplitArrangement.maximumPanes`).

**Change where drops land.** Edit the zone sizes in `Drop/DropMap.swift` and its tests. The label for each place is in `Reader+Drop.swift`, the movement in `DropOverlay.swift`.

**Support a new file type.** Extend `Importer.extensions` and `Importer.load(_:)` to produce a `PDFDocument`, add the UTI to `CFBundleDocumentTypes` in `project.yml`, regenerate, and add a case to `testImports`.

**Change animation feel.** Edit the durations and curve in `Design/Motion.swift`; everything uses them.

**Change a color.** Edit `Design/Palette.swift`; it has light and dark values side by side.

**Change the icon.** Edit `drawEmblem` in `Brand/Emblem.swift` (the shape) or the pane colors in `Tools/Icon.swift`, rerun the icon command in AGENTS.md, then rebuild. Background colors per appearance are in `Resources/TertIcon.icon/icon.json`. The welcome screen's `Mark` uses the same drawing, so it changes with the icon.
