# Test-session plugin set

`scripts/dev-loader.sh` applies a temporary test-session plugin configuration to
every user RuneLite profile (`~/.runelite/profiles2/*.properties`, never
`$rsprofile*`) right before launching the dev client, and restores every profile
to its exact previous state when the client closes.

This affects **test sessions only**. Your normal RuneLite profiles and settings
are left untouched outside a running dev-loader session.

The machine-readable source of truth is
[`scripts/test-session-plugins.conf`](../scripts/test-session-plugins.conf).
Pass `--no-test-set` to `scripts/dev-loader.sh` to skip all of these overrides
for a run, or `--dry-run` to inspect every planned change without writing
anything.

## Turned OFF during test sessions

All entries below are set to `false` while the dev client runs and restored to
their previous value (or removed if they were absent) on exit.

| Plugin | Profile key | Why |
| --- | --- | --- |
| Loot Tracker | `runelite.loottrackerplugin` | Unneeded sidebar panel and drop-tracking noise during dev testing. |
| High Scores | `runelite.hiscoreplugin` | Unneeded sidebar panel and lookup clutter during dev testing. |
| Skill Calculator | `runelite.skillcalculatorplugin` | Unneeded sidebar panel during dev testing. |
| Screen Markers | `runelite.screenmarkerplugin` | Overlay and sidebar clutter during dev testing. |
| Prayer Markers | `runelite.prayermarkersplugin` | Overlay clutter during dev testing. |
| Time Tracking | `runelite.timetrackingplugin` | Unneeded sidebar panel and timer noise during dev testing. |
| World Hopper | `runelite.worldhopperplugin` | Unneeded sidebar panel during dev testing. |
| Star Miners | `runelite.starcallingassistplugin` | Background star-tracking and sidebar clutter during dev testing. |
| Immersive Drops | `runelite.immersivedropsplugin` | Cosmetic drop animations and effects distract from plugin testing. |
| Immersive Pets | `runelite.immersivepetsplugin` | Cosmetic pet effects distract from plugin testing. |
| Immersive Skilling | `runelite.immersiveskillingplugin` | Cosmetic skilling effects distract from plugin testing. |

## Turned ON during test sessions

All entries below are set to `true` while the dev client runs and restored on
exit.

| Plugin | Profile key | Why |
| --- | --- | --- |
| XP Tracker | `runelite.xptrackerplugin` | Explicitly kept on for dev testing so XP gains remain visible. |
| Every plugin loaded this run | `runelite.<name>` (derived from `@PluginDescriptor`) | Guarantees that every plugin being tested in the current run is actually enabled, even if the client previously stored `=false` in a profile (for example `runelite.shoppingrunplugin=false` in `GroupShip`). The key matches RuneLite's `PluginManager.setPluginEnabled` convention: lowercased `configName` when set on `@PluginDescriptor` (e.g. `runelite.questroute`), otherwise the lowercased plugin main class simple name (e.g. `runelite.shoppingrunplugin`). |

## Plugin settings overridden during test sessions

| Plugin | Setting | Profile key & value | Why |
| --- | --- | --- | --- |
| Shortest Path | Show sidebar panel | `shortestpath.showSidebarPanel=false` | Keeps the Shortest Path sidebar icon/panel out of the way during dev testing while leaving Shortest Path routing enabled. |

## Safety and restore guarantees

- **Never runs while RuneLite is open:** `dev-loader.sh` refuses to start (and
  refuses `--restore`) if any RuneLite process is running, preventing concurrent
  writes to `profiles2/*.properties`.
- **Never touches `$rsprofile*`:** only user profiles returned by
  `profile_files()` are modified.
- **Pristine backup first:** before the first edit to any profile in a session,
  a copy is saved under `~/.runelite/dev-loader/backups/<timestamp>/`.
- **Record before write:** before modifying any key, the loader records its
  previous value (or `ABSENT` if the key was not present) in
  `~/.runelite/dev-loader/test-set-state.tsv`.
- **Exact restore on exit or after crash:** on client exit, `--restore`, or the
  start of the next `dev-loader.sh` run after a crash, every modified key is
  restored to its exact original value and every previously `ABSENT` key is
  deleted from the profile.
- **In-session edits to overridden keys are overwritten on restore:** restore
  puts every test-session key back to its pre-session value (or removes it if it
  was absent), overwriting any changes made to those keys during the session.
