# LibreSeed Labs — Mobile card layout pass

## Changes
- Added `scripts/mobile_card.gd`: on phones it rebuilds the fixed-size desktop card panels as a small icon + wrapped text on the first row and a full-width action button underneath. Card height follows the wrapped text, so descriptions are no longer clipped or drawn over the icon.
- Hooked it into the card panels (first line of `_ready`): upgrade, perk, boost, service, achievement, request, milestone, optimization and hack panels.
- Desktop is unchanged: `attach()` returns immediately when `Globals.is_mobile()` is false.

## Validation
- Opened in Godot 4.5 headless: project imports, all nine card scenes load and compile.
- With the platform forced to mobile at 380 px width, upgrade, perk, service, achievement, request, milestone and optimization cards laid out with no errors from `mobile_card.gd` (card heights 136-154 px).
- Not runtime-tested: boost card (needs the running Main scene) and hack card. Check both, plus a physical-device pass at 360x800, 390x844 and 800x360.
