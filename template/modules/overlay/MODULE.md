# Module: overlay

A declarative panel overlay: `OverlayTheme` (one look) + `OverlayRow` (the
vocabulary) + a panel overlay that stacks rows.

Harvested from `questpath-plugin`'s overlay system and trimmed to the
plugin-agnostic core. questpath's full version adds item sprites, skill icons,
wrapping item grids, multi-column packing and an icons-only display mode; lift
those from `OverlayRow.java` and `OverlayTheme.java` in that repo when a
plugin actually needs them, rather than carrying them here unused.

## Why rows instead of drawing code

Five overlays each drawing their own rectangles drift apart within a week. The
row vocabulary means layout is decided in one place, so "a line" means the
same thing everywhere and a new overlay is a list, not a paint method.

## The rule this module exists to enforce

`render()` runs every frame. The game state it describes changes once per
tick. So the overlay reads a snapshot and computes nothing. If `rows()` starts
calling the client, the work has moved to the wrong side of that line.
