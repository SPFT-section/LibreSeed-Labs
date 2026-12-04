# LibreSeed Labs 1.0.12 — Mobile Details & Thai UI Update

## Resource detail panel
- Repositions the selected-resource detail card to the side with more available room.
- Clamps the card to the visible viewport and reserves a safe area above the mobile bottom navigation.
- Uses canvas-aware coordinate conversion so camera zoom and device rotation do not place the card outside the screen.
- Recalculates the position while the card is open, including after viewport changes.

## Thai language support
- Adds Thai (`th`) to the language pack import and project translation list.
- Adds a Thai language choice in Settings.
- Adds Thai translations for common navigation, settings, actions, resource labels, and frequently used interface strings.
- Routes additional data-driven detail labels through Godot's translation lookup.
- Untranslated long-form descriptions and specialized item names still fall back to the source language; they are not presented as fully translated.

## Compatibility
- Preserves the existing gameplay, resource calculations, research, and boost systems.
- Keeps the desktop layout path unchanged.
