# Module backlog

Modules worth adding, and where the code to build them from already lives.
**Add to this list whenever a plugin needs something a second time** — the
second use is the signal that it belongs here rather than in that repo.

A module is `modules/<name>/` with `src/` (files copied in), optional `test/`,
optional `inject/` fragments (`imports.java`, `fields.java`, `startup.java`,
`shutdown.java`, `methods.java`, `config.java`), and a `MODULE.md` saying what
the module is *for* and what was deliberately left out.

## Shipped

| Module | Source |
| --- | --- |
| `overlay` | questpath `OverlayRow` / `OverlayTheme`, trimmed |
| `http` | Combat Vitals' hiscores gate, generalised |
| `pure-logic` | Combat Vitals `HealthRecovery` + its test, verbatim |
| `inventory` | questpath `OwnedItems`, trimmed |
| `stats` | new, wrapping `net.runelite.api.Experience` |
| `storage` | GIM Utilities `PluginFiles` / `GroupService.dataFile`: the Filepath API (`a4394ac`) |
| `scenarios` (in **core**, every plugin) | GIM `src/test/.../scenarios/`, plus Paste JSON, saved scenarios and realistic built-ins; see `core/SCENARIOS.md` |

| `report-bug` | new (RUNELITE-500): "Report a bug" settings switch, copy-ready Markdown report, opens Discord `#bug-reports`; no network from the plugin |
| `panel` | new (RUNELITE-745; setting removed in RUNELITE-817): minimal `PluginPanel` and `SidebarButton` manager with one fixed default priority. No `sidebarPosition` setting: RuneLite's drag order is the only control, and `HubRulesTest` + `preflight.sh` fail on that key |

Not a module but always on: `template/perf/` (the performance kit, lesson 15),
applied to every scaffold by `scripts/add-perf.sh`.

Every lesson behind these, with citations, is in `../../LESSONS.md`.

## Next, in rough order of how often they come up

**`infobox`** — `InfoBoxManager`, `InfoBox` / `Counter` / `Timer` subclasses,
image loading via `ImageUtil.loadImageResource`, removal in `shutDown`.
*No existing source to lift:* questpath has no `InfoBox` anywhere, so this one
gets written against RuneLite's API rather than harvested.

**`panel-sections`** -- richer collapsible sidebar sections (`CollapsibleGroup`, `PanelSections`) on top of the shipped `panel` module, when a plugin needs multi-section layouts. Source: quest-route `CollapsibleGroup` / `PanelSections`.

**`hotkey`** — `Keybind` config item, `HotkeyListener`, `KeyManager` register
**and** unregister. The unregister is the part people forget, and a leaked
listener survives the plugin being switched off.

**`ui-testkit`** — GIM Utilities `src/test/java/com/vinnyvangogh/testkit/ui/`
(`SwingDriver`, `ConfigPanelHarness`, `RuneLiteLook`; `055a2c8`), already
copied verbatim into Combat Vitals (`706641f`), so this is the second use.
Headless Swing driving (no `Robot`, no window), `plain(html)` for HTML labels
that collapse whitespace (`612f9b8`), and the `screenshots` Gradle task that
renders README images from made-up scenes (GIM `build.gradle:62-76`).

**`shortest-path`** — `ShortestPathBridge` exists three times (Quest Route
`4c54ee5`, GIM `cf7277f`, Combat Vitals `b73e158`). `PluginMessage`
`shortestpath`/`path` with `{"target": Set<WorldPoint>}`, `clear` with `{}`,
posted on the client thread and guarded against Shortest Path's assertion.

**`login-gate`** — GIM `LoginGate` (`7db23f3`) and CV `LoginSync`
(`284e099`): login, hop and profile switch values are a baseline, re-baselined
on any account-hash or `RuneScapeProfileChanged`, settled for a few ticks.

**`discord`** — GIM `DiscordSender` / `EventThreads` / `DiscordMerge`
(`d2c98dc`, `4355a04`): webhook posts grouped per member and kind, edited in
place, ids persisted, net values. Carries the third-party warning (config and
Hub manifest `warning=`).

**`voice`** — CV `VoiceLines` + `VoiceLinesTest` + `tools/voice/generate_voice.py`
(Kokoro `af_heart`; `1556075`). Quest Route wants it next (task-836945ed).

**`chat-command`** — `ChatCommandManager`, `ChatMessage` handling, and the
rule that outgoing chat is never modified after the user sends it.

**`notifier`** — RuneLite's own `Notifier`, which respects the user's
notification settings. Never `java.awt.SystemTray` directly.

**`ground-items`** / **`world-objects`** — spawn/despawn listeners maintaining
their own collection, which is what `AGENTS.md` asks for instead of scene
scans. Source: questpath `GroundItemOverlay`.

**`quests`** — reading quest state from the client (`Quest`, `QuestState`,
varbits). The thin part only. questpath's `QuestGraph` / `QuestClassifier` /
`QuestItems` are that plugin's product, not infrastructure, and do not belong
here.

## Deliberately not modules

- **Bank widget relocation** (questpath `BankTabLayout`, `BankButton`,
  `GrandExchangeButton`). They move real widgets and rebuild `Withdraw-*`
  actions onto them via `setAction`. That is two `AGENTS.md` lines at once —
  *no adding menu entries that cause actions to be sent to the server*, and
  *no moving click zones*. The read half (grouping, geometry, matching against
  a needs list) is clean; the write half cannot ship in a hub plugin. If a
  module is ever made from this, it takes the read half only.
- **Reflection bridges** (questpath `QuestHelperBridge`). Reaching into
  another plugin's classes means reflection, and reflection is an automatic
  rejection. A bridge over `PluginMessage` is fine: see `shortest-path` above.
- **A `utils` grab bag.** `AGENTS.md` asks for unused code to be removed; a
  template that ships unused helpers creates the exact review friction it was
  meant to save.
