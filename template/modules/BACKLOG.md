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

## Next, in rough order of how often they come up

**`infobox`** — `InfoBoxManager`, `InfoBox` / `Counter` / `Timer` subclasses,
image loading via `ImageUtil.loadImageResource`, removal in `shutDown`.
*No existing source to lift:* questpath has no `InfoBox` anywhere, so this one
gets written against RuneLite's API rather than harvested.

**`panel`** — a sidebar `PluginPanel` + `NavigationButton`. Source:
questpath `QuestpathPanel` (4565 lines — take the structure, the
`CollapsibleGroup` and `PanelSections`, not the content).

**`hotkey`** — `Keybind` config item, `HotkeyListener`, `KeyManager` register
**and** unregister. The unregister is the part people forget, and a leaked
listener survives the plugin being switched off.

**`storage`** — `.runelite/<slug>/` via `RuneLite.RUNELITE_DIR`, injected
`Gson`, writes off the client thread. Also: the `ConfigManager`
**RSProfile** distinction, which is the trap worth encoding. Source:
questpath `LoadoutStore`. See `references/api-traps.md`.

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
- **Cross-plugin bridges** (questpath `QuestHelperBridge`). Reaching into
  another plugin's classes means reflection, and reflection is an automatic
  rejection.
- **A `utils` grab bag.** `AGENTS.md` asks for unused code to be removed; a
  template that ships unused helpers creates the exact review friction it was
  meant to save.
