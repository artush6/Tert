# Changelog

What changed for people using Tert, newest first. The reasons behind technical choices are in [Docs/DECISIONS.md](Docs/DECISIONS.md). Changes before 1.2.0 are in the Git history.

## 1.5.0 (2026-12-29)

### New

- **Anonymous reports, if you agree.** On the second launch Tert asks whether it may share which features are used and where it crashed. Nothing is sent before you answer, and never your documents, their names or what you search for. Change it in Settings, under General.

## 1.4.0 (2026-12-29)

### New

- **A download.** Tert comes as a disk image for Apple silicon and Intel, so you no longer need Xcode.
- **Update checks.** Once a day Tert looks on GitHub for a new version. A small button appears at the top right when there is one, and Settings has the download. Nothing installs by itself, and you can turn the check off.
- **A flat, white look.** One white surface with thin lines instead of glass, and the paper lies on it with a soft shadow. What is selected has a very light gray fill, and everything you can press has the same shape. The dark appearance follows the same design.
- **The library.** Every document you open is kept with its cover, newest first. Pin, find by name, or browse by folder. It replaces the welcome screen, and your history no longer depends on the list macOS keeps.
- **Contents in the side bar.** Chapters, with the current one marked as you read. When a PDF has no contents list, Tert finds the headings in its text. That covers documents exported from chat assistants, and exercise sheets.
- **Page marks.** Short lines at the right edge stand for the same contents as in the side bar, or for pages when a document has none. A long list scrolls. Point at them for a list with a picture of each page, and click to go there. In the dark appearance the lines are dark on the paper and light beside it.
- **Tab groups in every window.** Make a group in one window and use it in all of them.
- **Tert's own menus** everywhere in the window, with drawings for layouts and splits. Arrow keys and Return work in them.

### Changed

- **A rounder icon.** The two pages in the app icon and in the header have round corners, like the buttons.
- The header shows only icons. Point at one for its name. The two-page mark and the tab group beside it are one button.
- Animations share the same speeds. Bars, menus, tabs and panes also leave smoothly, for example when you enter focus mode or full screen.
- The page and zoom controls are a small display in the corner of the active pane. Point at it for the buttons.
- The side bar sits beside the pages instead of over them, is open by default and closes by itself in narrow windows. Its size buttons are gone: drag its edge. Thumbnail spacing is in Settings.
- A split tab is one tab with all its titles, and the active one is dark. The close button appears under the pointer.
- The small chevrons in split tabs are gone. Replace a pane's document from the menu of its first button, or drop a file on it.
- The active pane no longer has an outline.
- In focus mode the top bar stays while a menu is open.
- The list view and sorting by name of the welcome screen are gone.

## 1.3.0 (2026-12-24)

### New

- **Drag tabs.** Drag a tab by its title onto the side of a page to split, along the tab bar to reorder, or out of the window to open it in a new one. The picture under the pointer turns into a small window once you leave.
- **More than one window.** File → New Window (⇧⌘N), or Window → Move Tab to New Window. Tabs can be dragged between windows, and every window reopens the next time you start Tert.
- A pane dragged out of the window by its first button opens in a new window.

### Changed

- The saved session has a new list for additional windows. Version 1.2.0 ignores it and opens only the first window.

## 1.2.0 (2026-12-24)

### New

- **More than two panes.** A tab can hold up to six panes in any mix of rows and columns. The split button opens a menu with ready-made layouts, equal sizes and closing panes, and its icon shows the current layout.
- **Pane buttons.** Move the pointer over a pane in a split to divide it again or close it. Drag its first button to move the pane or swap it with another. Click that button for more, such as moving the pane to its own tab.
- **Drag and drop everywhere.** Drop files on the tab bar, on any side of a pane or in its middle, on the welcome screen, and in focus mode or full screen. An animated preview shows where they will go.
- Double-click a divider for equal sizes.

### Changed

- **Split Right** and **Split Below** in the Window menu always add a pane. They used to turn an existing split.
- Clicking the split button opens its menu. ⌘D still splits the document or goes back to one pane.
- Tabs from earlier versions reopen as before. The saved session now also records layouts with more than two panes. An older version can open it, but shows at most two of them.

### Fixed

- Toolbar icons were cropped on displays that aren't Retina, most visibly after moving the window between displays.
- Files dropped on a page did nothing.
- Pages moved up a little on every tab switch, and shifted when the window was resized.
