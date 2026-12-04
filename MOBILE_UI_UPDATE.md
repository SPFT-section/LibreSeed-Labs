# LibreSeed Labs 1.0.10 — Mobile UI Update

## Mobile-first layout
- Reworked the HUD for narrow portrait screens rather than uniformly scaling the desktop layout.
- Compact resource/status area with a smaller storage card and tighter currency spacing.
- Replaced the fixed seven-button bottom row with a horizontal swipe/scroll navigation rail.
- Kept navigation buttons and schematic access as separate, thumb-friendly touch targets.
- Moved desktop tools above the bottom navigation so the two control groups do not overlap.
- Expanded selection actions into a full-width mobile action strip.
- Moved desktop/research screen switching to the upper-right corner.
- Converted side menus and the window category chooser into phone-sized sheets.
- Re-applies layout after viewport changes and device rotation.
- Desktop layout path remains unchanged.

## 1.0.11 — Mobile UX bug fixes
- Fixed the mobile tools toolbar sizing: its width now accounts for all four controls instead of reserving room for only two.
- Added enough vertical space for toolbar and selection-action panel padding so touch controls are not clipped.
- Explicitly clips the horizontally scrolling navigation rail and gives it a stable touch height.
- Kept the desktop layout path unchanged; mobile layout continues to recalculate on viewport changes and rotation.
