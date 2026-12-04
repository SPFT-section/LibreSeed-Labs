# LibreSeed Labs v1.0.14 — Thai Technical Language Review

## What changed
- Reviewed the complete Thai column in `locale/locale.csv` (1,174 translation keys).
- Reworked technical descriptions and tutorial/help text for natural Thai sentence structure and consistent terminology.
- Standardized terms for resources, research, upgrades, perks, boosts, hacking, files, nodes, clock cycles, GPU/CPU speed, and file modifiers.
- Translated remaining interface labels, status messages, tutorial steps, achievement descriptions, and missing-key source strings.
- Preserved programming-language and data-type notation where it is semantically important, such as `HashMap[String]`, `Array[BigInt]`, `bool`, `int`, `float`, `char`, `Vector`, `BitFlag`, `BigInt`, and `Decimal`. Common hardware and platform abbreviations such as CPU, GPU, FPS, AI, AGI, and IDE are retained, with Thai explanations where appropriate.
- Preserved localization keys, CSV column structure, markup tags, numeric values, and game balance values.

## Validation
- 1,174 localization rows; no empty Thai translations and no duplicate keys.
- All non-empty `name`, `description`, and `title` keys found in `data/*.json` are present in the localization table.
- Thai translation remains listed in `project.godot` and is generated from `locale/locale.csv` by Godot's CSV translation importer.
- Godot is not installed in this environment, so editor import and in-game rendering have not been runtime-tested. Open the project in Godot once to import/regenerate `locale/locale.th.translation` before running/exporting.

## Notes on terminology
Some names remain in English when they are proper names, product/coin names, node identifiers, or exact programming/API types. These are intentional and are not untranslated prose.
