# LibreSeed Labs v1.0.17 — Compact Mobile UI Pass

## Changes
- Reduced the mobile UI default scale to 0.9 and added a one-time settings migration so existing mobile saves receive the compact default.
- Adjusted the allowed mobile UI scale range to 0.7–1.2.
- Reduced mobile HUD button sizing, navigation/tool-bar heights, gaps, side padding, status-card width, and selected status text sizes.
- Kept mobile controls at a practical minimum touch size of 40 logical pixels.
- Desktop sizing and gameplay/resource/research calculations are unchanged.

## Validation
- Static source edits and ZIP integrity checked.
- Godot editor/runtime is not available in this environment; physical-device layout and interaction tests remain necessary.
- Recommended checks: 360×800, 390×844, and 800×360; verify bottom navigation, tools, menus, popups, research details, and dialogs.
