# Codebase map

Where each piece of Tert lives. Paths are under `Tert/` unless they start elsewhere.

## Every file

### App/
| File | What it does |
|---|---|
| `main.swift` | Starts `NSApplication` with the `App` delegate |
| `AppDelegate.swift` | `App`: builds the window (hidden title, empty unified toolbar for the 52 pt title bar), applies the appearance, restores the session, routes Finder opens, saves the session at quit, full-screen hooks |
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
| `Reader+Files.swift` | Open panel, sample PDF, `open(_:beside:replace:)`, password prompt |
| `Reader+Session.swift` | Save the session and load groups as needed |
| `Reader+Preferences.swift` | `applyPreferences()`: reacts to Settings |
| `Pane.swift` | One side of the reader: PDF view, fit-to-page, page gap, zoom badge |
| `ReaderPDF.swift` | `PDFView` subclass: content insets, `go(to:)` fix, horizontal wheel scrolling |
| `ReadingLayout.swift` | The six layouts, their PDFKit settings, column count and SF Symbol |
| `HeaderBar.swift` | Transparent header strip: drags the window, passes scrolls to the page |
| `ZoomBadge.swift` | The glass "125%" badge that pops up when zoom changes |

### Tabs/
| File | What it does |
|---|---|
| `Tab.swift` | `Position` (where a pane is in a document) and `Tab` (one or two positions + split shape) |
| `TabViewport.swift` | Clips and side-scrolls the tab strip |
| `Reader+Tabs.swift` | Select / render / close tabs, split and swap, tab and layout menus |
| `TabGroup.swift` | A set of tabs with a name, selection and optional pending session |
| `GroupSession.swift` | Save and restore tabs, including legacy records |
| `Reader+Groups.swift` | Menus for creating, moving, switching, renaming and ungrouping |
| `Reader+TabStrip.swift` | Arrange the titles and selection marker |
| `TabItem.swift` | Title and controls for one side of a tab |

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
| `Palette.swift` | App colors (`canvas`, `paper`, `panel`, `ink`, `hairline`, hover/selected/pressed fills) |
| `Motion.swift` | Durations, curve, `Motion.run`, `appear`, `grow`, `press`, `transition`; honors Reduce Motion |
| `Surface.swift` | Flipped, layer-backed base view with fill, radius and border |
| `Panel.swift` | Solid rounded panel with hairline and shadow (sidebar, settings groups) |
| `Glass.swift` | Liquid Glass with a blur fallback |
| `Button.swift` | The app's button: plain/primary/clear styles, hover/selected states, SF Symbol icons, press bounce |
| `Command.swift` | Closure-based `NSMenu` items |
| `Label.swift` | `label(_:_:weight:color:)` helper |
| `EdgeFade.swift` | Gradient under the header |
| `DropSurface.swift` | Root view that accepts dropped files and shows the drop outline |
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

**Support a new file type.** Extend `Importer.extensions` and `Importer.load(_:)` to produce a `PDFDocument`, add the UTI to `CFBundleDocumentTypes` in `project.yml`, regenerate, and add a case to `testImports`.

**Change animation feel.** Edit the durations and curve in `Design/Motion.swift`; everything uses them.

**Change a color.** Edit `Design/Palette.swift`; it has light and dark values side by side.

**Change the icon.** Edit `drawEmblem` in `Brand/Emblem.swift` (the shape) or the pane colors in `Tools/Icon.swift`, rerun the icon command in AGENTS.md, then rebuild. Background colors per appearance are in `Resources/TertIcon.icon/icon.json`. The welcome screen's `Mark` uses the same drawing, so it changes with the icon.
