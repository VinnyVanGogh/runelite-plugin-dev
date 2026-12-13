---
name: runelite-plugin-build
description: Use when scaffolding a new RuneLite plugin or writing plugin code - covers the scaffold script, the modules, engineering conventions (tick snapshots, overlays, threading, config freezing), and how to verify work you cannot test yourself. Use after runelite-compliance has given a verdict.
---

# Building a RuneLite plugin

**Announce it:** "Using runelite-plugin-build to scaffold/extend <plugin>."

**Compliance comes first.** If `BRIEF.md` Phase 0 is empty, stop and run
`runelite-compliance`. Building before the verdict is how a week's work meets
a rule it was never going to pass.

## Scaffolding

Never `mkdir` a plugin by hand. The template carries a dozen decisions that
took real time to get right and are invisible until they bite.

```sh
~/Documents/dev/runelite-plugin-dev/scripts/new-plugin.sh "Slayer Ledger" \
  --description "Tracks slayer task progress" \
  --tags "slayer,task,tracker" \
  --with overlay,stats
```

Modules: `overlay`, `http`, `pure-logic`, `inventory`, `stats`, `storage`, `report-bug`, `panel`. Each has a
`MODULE.md` saying what it is for and what was deliberately left out. Planned
modules and where their source lives are in `template/modules/BACKLOG.md` —
**add to that file whenever a plugin needs something a second time.**

What the script does that matters:

- pins `runelite-client` to the newest **release** (never `<latest>`, which is
  routinely a `-SNAPSHOT`), because the Hub builds one commit and a floating
  dependency means a build that passed yesterday fails today;
- sets the config group from the slug and writes it into `CLAUDE.md` under
  "frozen", because it is;
- keeps the macOS `--add-exports java.desktop/com.apple.eawt` line, without
  which `./gradlew run` dies on a Mac and nowhere else;
- vendors the Hub scripts into `scripts/` so they work with no shared paths;
- sets `@PluginDescriptor(internalName)` so the Filepath API works;
- ships `HubRulesTest`, which fails `./gradlew build` on `java.io.File`,
  `RUNELITE_DIR`, `getResource(`, reflection, subprocesses and class loading,
  and on any string literal the RuneLite font cannot draw (a broken-box glyph;
  `// glyph-ok` on the line opts out a literal that is never displayed),
  and on any config `description` or `setToolTipText` literal over 60 characters
  with no `<br>` (use `Tooltips.wrap` for tooltips built in code);
- ships `tools/tokens.py` (the Hub's automatic review skips plugins over 200k
  tokens) and `SETUP.md`, and gitignores agent files.

**Read `LESSONS.md` in this repo before starting.** Every lesson a plugin
paid for is there with its citation. If this work hits a Hub review comment,
a compliance fix or a reusable pattern, add it to the template or file a
follow-up task, and say which in the done summary (`CLAUDE.md`).

## Conventions that earned their place

### One snapshot per tick, dumb renderers

The plugin rebuilds an immutable snapshot on `GameTick` and publishes it to a
`volatile` field. Overlays read the latest snapshot and compute nothing.

The reason is arithmetic: an overlay runs every frame, the game state it
describes changes once per tick. Anything computed in `render()` is computed
roughly fifty times more often than it can change. `AGENTS.md` says the same
thing as a rule; this is why.

Replace the snapshot wholesale, never mutate it. A reader on another thread
then sees one consistent moment rather than a mix of two.

### Overlays use our style, never the stock look (hard rule)

Every overlay draws through the plugin's own style: `OverlayTheme` from the
`overlay` module, or an `OverlayStyle` like GIM's (`OverlayStyle.frame` wraps a
stock component in our ground, edge and shadowed text, and is an accepted
pattern). A bare `OverlayPanel`, `PanelComponent`, `TitleComponent` or
`LineComponent`, or white `renderTextLocation` text (`Color.WHITE`, a static
`WHITE`, `new Color(255, 255, 255)`, or a variable set to one), is the stock
RuneLite look and is not allowed (Board 2026-12-10). A class must call
`OverlayStyle.x` / `OverlayTheme.x`, not just import or name it. `OverlayRulesTest`
fails the build and is the real gate; `scripts/preflight.sh` warns early. Do not
argue it down to "just a small overlay".

### Separate the arithmetic from the client

**You cannot verify in-game behaviour yourself.** That constraint should drive
the architecture, not just the test plan. Every piece of logic moved into a
pure class is a piece you can prove correct before handing the user something
to look at.

If a value is *recovered* rather than *read*, return a **range**, not a guess.
A midpoint presented as a fact is the claim that gets a plugin uninstalled.

### `startUp` and `shutDown` are mirrors

Everything registered is unregistered: overlays, listeners, key bindings,
scheduled futures. `shutDown` never blocks — no `awaitTermination`, no joins,
no sleeps. A leaked listener survives the plugin being switched off, which
users experience as the plugin being broken.

### Events, not scans

Maintain your own collection from spawn/despawn and `ItemContainerChanged`
events. Never walk the scene on a tick.

### The config group is frozen from the first published version

Renaming the group or any `keyName` silently resets that setting for every
user who has it. Before anything ships this is free; after, it needs a
migration and a good reason. Decide it at scaffold time.

There is a second config trap: `ConfigManager.getConfiguration` is scoped to
the **RuneLite profile**, `getRSProfileConfiguration` to the **RuneScape
account**. Anything belonging to a character needs the latter, or a second
account logging in under the same profile silently sees and overwrites the
first one's data. See `references/api-traps.md`.

### Login is a baseline, never progress

Login, hop and profile switch replay every stat and varbit. Record them as the
baseline, re-baseline on any account or profile change, and do nothing at all
for an account outside the plugin's group. GIM and CV both shipped this bug
before it was a convention; see `references/conventions.md`.

### Use the API's constants

`net.runelite.api.gameval` for ids, `net.runelite.api.Experience` for the xp
table, `FontManager` for fonts, `LinkBrowser` for urls, `Notifier` for
notifications. A second copy of the xp table in your repo is a second copy to
get wrong.

## Verifying

`./gradlew build` compiles and runs the tests. That is the only gate that can
be run without a person.

`./gradlew run` launches a developer client. **Do not attempt to verify
in-game behaviour, and never automate game input** — it violates Jagex's
third-party client guidelines and risks the user's account.

**Performance is part of done.** Every scaffold carries the perf kit
(`scripts/add-perf.sh` retrofits an older plugin): `PerfProbe` calls around
tick handlers, subscribers, overlay `render`, panel rebuilds and lookup queues;
a `*PerfTest` extending `PerfHarness` per heavy path with made-up fixture data;
`./gradlew runLowEnd` (2 CPUs, small heap) and `./gradlew perfReport` before
declaring done. Budgets: 1 ms avg / 5 ms max client thread per tick, 0.5 ms p95
overlay, 100 ms stall. See the plugin's `docs/PERFORMANCE.md`.

So, when a change is done:

1. Offer to run `./gradlew run`.
2. Point at the Jagex account login instructions:
   <https://github.com/runelite/runelite/wiki/Using-Jagex-Accounts>
3. Say **specifically what to look at** — the golden path and the edge cases
   worth exercising. "Test the plugin" wastes the user's time.
4. Wait for confirmation. A clean JVM start is not a passing test, and
   reporting one as if it were is the fastest way to lose the user's trust in
   everything else you report.

## Before the PR

`scripts/preflight.sh --build`, then the `runelite-hub-submit` skill.

## Further reading in this skill

- `references/conventions.md` — the longer form of the above, with the code.
- `references/api-traps.md` — RuneLite API behaviours that are surprising and
  expensive: RSProfile config, boosted vs real levels, bank readability,
  health ratio quantisation, widget ids.
