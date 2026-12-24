# Changelog

What changed for people using Tert, newest first. The reasons behind technical choices are in [Docs/DECISIONS.md](Docs/DECISIONS.md). Changes before 1.2.0 are in the Git history.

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
