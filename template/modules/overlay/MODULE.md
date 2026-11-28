# Module: overlay

A `CardOverlay` subclass that describes its card as rows, drawn with the
shared overlay/panel kit (`template/kit/`, vendored into every plugin under
`<package>.kit` by `scripts/new-plugin.sh`). The look is the overlay standard,
`docs/overlay-standard.md`: dark slate card, 3px accent stripe, uppercase
title, aligned label/value rows, progress bars instead of "x to go" prose,
dimmed when idle.

This module is only the plugin-side file: `<Prefix>Overlay.java` plus the
`OverlayManager` registration. Everything visual is in the kit; see
`docs/kit.md` for the component list and how a plugin adopts it.

## Why rows instead of drawing code

Five overlays each drawing their own rectangles drift apart within a week. The
row vocabulary means layout is decided in one place, so "a line" means the
same thing in every plugin and a new overlay is a list, not a paint method.

## The rule this module exists to enforce

`render()` runs every frame. The game state it describes changes once per
tick. So the overlay reads a snapshot and computes nothing. If `card()` starts
calling the client, the work has moved to the wrong side of that line.

## Replaced

The earlier `OverlayRow` / `OverlayTheme` pair (questpath's brown-gold panel)
was removed: it is the "stock RuneLite box" look the standard bans.
