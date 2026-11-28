# Screenshots to take (Board)

Computer use was not available in the run that built the Hub push gate
(`tools/hub_ready.py`), and this repo is the toolchain, not a plugin: it has no
panel or overlay of its own to capture. So there is nothing to retake here.
Each plugin repo needs its own shot list before its next Hub submission.

## Per-plugin shot list (copy into the plugin's `docs/screenshots-todo.md`)

Run `python3 tools/hub_ready.py .` in the plugin; its fix list names every
stale or missing file. Then, on the Mac: `./gradlew run`, log in through the
saved launcher session, and for each row below capture the RuneLite window
only, crop to the panel or overlay, and save under `docs/images/`.

| # | Where to stand / what to open | File |
| --- | --- | --- |
| 1 | Anywhere in game; open the plugin's side panel, first tab | `docs/images/<tab-slug>.png` |
| 2 | Same panel, each further tab (one shot per tab) | `docs/images/<tab-slug>.png` |
| 3 | Scene where the overlay draws, each overlay state (idle, active, warning) | `docs/images/overlay-<state>.png` |
| 4 | Config panel, the plugin's settings page | `docs/images/settings.png` |

Rules: placeholder names only (`GIM1`, `GIM2`); blur other players' names in
chat, over heads and on the minimap; do not automate game input to reach a
state; shots must be newer than the last commit touching a `*Panel*` or
`*Overlay*` class, or `hub_ready.py` fails.
