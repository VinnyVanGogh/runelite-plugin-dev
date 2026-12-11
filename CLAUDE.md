# RuneLite Plugin Development Instructions

## RuneLite Plugins: ALWAYS ON

**Any RuneLite plugin work starts in `~/Documents/dev/runelite-plugin-dev`.**
Never `mkdir` a plugin by hand, and never write plugin code before the
compliance verdict exists.

**Every plugin is created under `~/Documents/dev/runelite_plugins/`**, one
directory per plugin, each its own git repo. That is `new-plugin.sh`'s default
target, so scaffolding normally puts it there without being asked: but never
put a plugin anywhere else, and never leave one loose in `~/Documents/dev`,
where a RuneLite repo cannot be told apart from everything else in there.
`runelite-plugin-dev` itself stays put: it is the toolchain, not a plugin.

Three skills, in order, and the order is the point:

1. **`runelite-compliance`**: before designing anything. A plugin is rejected
   for *what it does*, not how it is written, so the verdict comes before there
   is any code to attach it to. Every feature needs the rule it lands near and
   a precedent that shows it is allowed, both written into `BRIEF.md` Phase 0.
2. **`runelite-plugin-build`**: scaffold with
   `scripts/new-plugin.sh "Name" --with overlay,stats`, then follow the
   conventions. The template carries decisions that are invisible until they
   bite.
3. **`runelite-hub-submit`**: manifest, `scripts/preflight.sh --build`, PR
   body, and the watcher.

**Remind me** if I start plugin work without the scaffold, or start writing
features with `BRIEF.md` Phase 0 still empty.

Three things that are not negotiable and cost the most when missed:

- **Reflection, subprocesses, JNI and dynamic classloading are automatic
  rejections.** Reflection is the obvious way to reach another plugin and it
  is never the answer. The sanctioned channel is
  `net.runelite.client.events.PluginMessage`: it ships in `runelite-client`,
  so both plugins have the type, and its payload is a plain
  `Map<String, Object>`, so nothing crosses a classloader. Check whether the
  target plugin has an `onPluginMessage` receiver before concluding anything.
- **The config group and every `keyName` freeze at the first published
  version.** Renaming one silently resets that setting for every user. The
  scaffold derives the group from the slug and refuses a slug already on the
  Hub, so both decisions are made in the first minute and then stand.
- **I cannot verify in-game behaviour and must never automate game input**:
  it violates Jagex's third-party client guidelines and risks the account. A
  clean `./gradlew run` is not a passing test. Hand the user something
  specific to look at and wait.

## Performance budgets are part of done: ALWAYS ON (Board 2026-11-18)

Every plugin carries the perf kit (`template/perf/`, `scripts/add-perf.sh`):
client thread under 1 ms avg / 5 ms max per tick, overlay under 0.5 ms p95,
event-thread stall under 100 ms. A change is not done until the heavy paths
have `PerfProbe` calls and a `*PerfTest`, and `./gradlew runLowEnd` /
`perfReport` show nothing over budget. Monitoring code stays in `src/test`;
nothing that samples threads ships in a Hub build. Retrofit an older plugin
with `scripts/add-perf.sh <plugin-dir>`.

## Panel UI: ALWAYS ON (Board 2026-12-10)

Panel text uses `ReadableLabel` / `IconButton` / `ShortLabel` (the `panel`
module); `UiRulesTest` must pass. You can always read the full text, and every
short label or icon has hover text.

## Every lesson goes back into the template: ALWAYS ON (Board 2026-11-15)

Applies to every run in the RuneLite organization, in this repo or any plugin
under `~/Documents/dev/runelite_plugins/`.

If the run **hit a Plugin Hub review comment, made a compliance fix, or
produced a pattern a second plugin would reuse**, then in the same task either:

1. **add it to the template**: `template/` code, `HubRulesTest` or
   `scripts/preflight.sh` check, a `template/modules/BACKLOG.md` entry, and the
   matching `skills/*` text; plus one row in `LESSONS.md` citing the commit,
   PR or review comment; or
2. **file a follow-up** StayPoint task in the RuneLite organization against
   `~/Documents/dev/runelite-plugin-dev` (`staypoint_task_create_child`),
   naming the lesson, its citation and where it belongs in the template.

The done summary and the Ship Review card carry exactly one of these lines:

    Template lessons: added <LESSONS.md row / paths>
    Template lessons: follow-up <task id>
    Template lessons: none (nothing reusable, no review or compliance finding)

A plugin repo never edits this template from its own task branch: the template
change is its own commit here (or the follow-up task), so the plugin PR stays
reviewable on its own. `LESSONS.md` is the ledger; read it before starting
plugin work so a lesson is never paid for twice.
