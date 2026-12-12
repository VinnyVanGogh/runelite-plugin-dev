# Plugin Dev Kit — Standalone RuneLite QA, Checklists & Scenarios Plugin

**Status:** Design Specification (`RUNELITE-483` / `task-f689bd97`)  
**Date:** 2026-11-19 (amended 2026-12-10: Record/Stop + background recordings, §4.5; build plan re-homed under `RUNELITE-757`, see §10)  
**Home:** the `devkit/` Gradle module inside `runelite-plugin-dev` (this repo), package `com.vinnyvangogh.devkit`, as built by PR #29 (Dev Kit 3a). It is **not** a separate plugin repo under `runelite_plugins/`.  
**Names (all match PR #29):** display name `Dev Kit`; `internalName = "runelite-devkit"`; `PluginMessage` namespace and `@ConfigGroup` / data-dir slug `devkit`. *(Board rule 2026-12-10: the Dev Kit is **DEV-ONLY** (`developerPlugin = true`) and **never goes on the Plugin Hub**, so nothing here "freezes at first Hub publish". Config keys are still treated as stable for our own testers. Board review 2026-12-11 aligned the doc to #29's names and home; the old `plugin-dev-kit` slug and `plugin-dev-kit-plugin` repo are gone from this doc. The host still accepts the legacy `plugin-dev-kit` namespace during transition, as #29's `isDevKitNamespace` does.)*

---

## 0. Executive Summary

Today, our manual testing harness (**Scenarios (dev)**, `template/core/SCENARIOS.md`) is copied as **17 Java files and 11 JSON files (~2,500 lines)** into `src/test` of each plugin repository. Maintaining seven copies across our owned plugins already caused version drift (`PR #3` vs `PR #5`), ~20-turn port tasks per plugin, and cannot load inside sideloaded JARs built by `scripts/dev-loader.sh` (`./gradlew jar` excludes `src/test`). Worse, it only injects synthetic events—it gives the tester no structured checklist to work through in-game and no automatic capture of what the game and plugin were actually doing in the seconds before a check failed.

**Plugin Dev Kit** replaces those per-repo `src/test` copies with **one standalone, dev-only RuneLite plugin** (`Dev Kit`, `developerPlugin = true`, sideloaded via `scripts/dev-loader.sh`, never published to the Plugin Hub) housing two modes in a single 225 px sidebar:

1. **Checklists (QA & Failure Recorder):** Paste one or more JSON checklists from the clipboard (supporting multiple concatenated or Markdown-fenced JSON chunks in a single paste) or load from disk via `Filepath.Chooser`. As you test in-game, a bounded ring buffer continuously records the **last *N* seconds (default 10 s)** of **local-player-only** game events and opted-in plugin/overlay telemetry. Clicking **Fail** on any step immediately freezes the preceding 10 s buffer, captures a next-frame canvas screenshot (`DrawManager`), attaches your failure note, scrubs all player names, and writes an exportable JSON + Markdown bug report to `.runelite/plugin-data/devkit/results/`. *(Board amendment 2026-12-10, §4.5: the same recorder also has manual **Record / Stop** buttons for a capture of any length, and always records in the background into small compressed recordings, keeping only the last N (10–30, default 30), so you can look back at something you did without redoing it. The 10 s buffer still dumps on **Fail**.)*
2. **Scenarios (Synthetic Event Driver):** The existing Scenarios + Paste JSON + Saved Scenarios harness (`RUNELITE-227`, `RUNELITE-424`), moved out of per-plugin `src/test` into Plugin Dev Kit, targeting any chosen plugin via a private `EventBus` (zero target-plugin code for core RuneLite events) and `PluginMessage` (`namespace = "devkit"` for plugin-specific kinds, sub-subscribers, `DryRun` output wrapping, and state probes).

---

## 1. Research Phase: Existing Work, Code Map & Verified Assumptions

### 1.1 Existing Work Audit

| Reference | Repo / PR / Task | What Exists & How Plugin Dev Kit Builds on It |
| --- | --- | --- |
| `RUNELITE-227` (`task-0714f81c`) | `runelite-plugin-dev#3` (`67b8266`) | Built the original `src/test` Scenarios sidebar, `ScenarioParser`, `Paste JSON`, `ScenarioStore` (`Filepath`), and 6 built-in JSON scenarios. Reused directly as the Scenarios engine. |
| `RUNELITE-424` (`task-69a8cd61`) | `runelite-plugin-dev#5` (`a505d3b`) | Added `PrivateBus` (single-plugin targeting without reflection), `DryRun` (off by default so real webhooks stay real unless toggled), 225 px 2×2 button grids, and 5 Discord showcase scenarios (`07..11`). Preserved verbatim in behavior. |
| `task-e33b3ce5` + PRs `#4, #6, #7, #8` | `scripts/dev-loader.sh`, `scripts/publish-runelite-share.sh` | Builds every repo under `~/Documents/dev/runelite_plugins/10-plugins-owned/` at newest `main`, sideloads `*.jar` into `~/.runelite/sideloaded-plugins/`, and mirrors to `/Users/Shared/RuneLite/plugins` + `~/Shared/RuneLite/plugins`. PR #29 teaches `dev-loader.sh` to build the in-repo `devkit/` module and sideload its jar the same way, which gives automatic multi-plugin loading and Windows/VM distribution without a separate repo. |
| `RUNELITE-757` / `758` / `759`; PR `#29` (`staypoint/task-0d9f6759`, open) | Dev Kit parent and its 3a / 3b children | PR #29 is the Dev Kit 3a host: `devkit/` module, `DevKitPlugin` (`internalName = "runelite-devkit"`, `developerPlugin = true`, `MSG_NAMESPACE = "devkit"`), `DevKitPanel`, `ScenarioLoader`, `PrivateBus`/`DryRunLog`. Its test status was unverified when last read. This design is built on top of it, not beside it. |
| `RUNELITE-217` (`task-cadd4adb`) | `runelite-plugin-dev#2` (`e44270c`), `docs/runelite/hub-rules.md` | Catalogued all 26 automated bot (`reviewbot` / `plugin-hub-tooling`) and maintainer rules (`R01`–`R26`). Drives every API choice in §4. |
| Per-plugin Scenario rollouts | `RUNELITE-437` (`Build Guard` PR #10, merged), `RUNELITE-438` (`Bank Views` PR #12, merged), `RUNELITE-441` (`Quest Route` PR #36, merged); pending: `RUNELITE-433` (`Combat Vitals`), `RUNELITE-435` (`GIM Utilities`), `RUNELITE-439` (`Return Sets`), `RUNELITE-440` (`Player Compare`) | Three plugins merged the 2,500-line `src/test` copy; four have not merged yet. **Superseding the four unmerged rollout tasks immediately saves ~9,500 lines of duplicate test code.** |

### 1.2 Code Map (`file:line` References)

| Component Today | Location | Role in Plugin Dev Kit Migration |
| --- | --- | --- |
| Plugin entrypoint & owner lookup | `template/core/src/test/java/__PKGPATH__/scenarios/ScenariosPlugin.java:30-126` | Superseded by `DevKitPlugin.java` in `devkit/src/main/java/com/vinnyvangogh/devkit/` (PR #29); discovers all loaded plugins dynamically via `PluginManager.getPlugins()`. |
| Sidebar Swing UI (225 px safe) | `template/core/src/test/java/__PKGPATH__/scenarios/ScenarioPanel.java:31-336` | Evolves into `DevKitPanel.java` (exists in PR #29) with top mode switch (`Checklists` \| `Scenarios`), shared Target picker, `Dry run` checkbox, and log pane. |
| Single-plugin isolated bus | `template/core/src/test/java/__PKGPATH__/scenarios/PrivateBus.java:17-56` | Kept for Tier 1 core RuneLite event delivery (`new EventBus().register(targetPlugin)`, zero reflection). |
| Output dry-run wrapper | `template/core/src/test/java/__PKGPATH__/scenarios/DryRun.java:16-62` | Kept; controlled across classloaders via `PluginMessage("devkit", "dry-run", ...)` instead of a per-classloader static singleton. |
| Core event factories & constants | `template/core/src/test/java/__PKGPATH__/scenarios/CoreKinds.java:29-120`, `EventKinds.java:17-100`, `Fields.java:19-217` | Kept in `devkit/`; extended with `gameval` constants (`ItemID`, `InterfaceID`, `InventoryID`). |
| Scenario JSON parser & expect model | `template/core/src/test/java/__PKGPATH__/scenarios/ScenarioParser.java:34-328`, `Scenario.java:7-49` | Refactored for `src/main` to the house standard (see §5.3: `@Inject Gson`, `getResourceAsStream` index, no `java.nio.*` or `JarURLConnection`; advisory, since the Dev Kit never reaches the Hub bot). `Scenario.Expect` (`Scenario.java:32-48`) bridges into Checklist probes. |
| Sandboxed `Filepath` storage | `template/core/src/test/java/__PKGPATH__/scenarios/ScenarioFiles.java:20-139`, `ScenarioStore.java:16-91`, `template/modules/storage/src/__CLASS_PREFIX__Files.java:20-85` | Unified into `DevKitStorage` (`scenarios/`, `checklists/`, `results/` under `getPluginDirectory()`), removing `java.nio.charset.StandardCharsets` and `java.nio.file.StandardCopyOption` (house standard, `R02`; the same code is reused in Hub-bound bridge modules). |
| Sub-bus registration pattern | `group-ironman-plugin/.../GroupIronmanPlugin.java:154` (`eventBus.register(group)`), `GimEventKinds.java:22-72` | Explains why `PrivateBus.register(plugin)` alone misses child subscribers like `GroupService`—solved by Tier 2 `PluginMessage` forwarding (§2.3). |
| Next-frame screenshot pattern | `group-ironman-plugin/.../GroupEventEngine.java:156` (`@Inject DrawManager`), `docs/runelite/hub-rules.md:114` (`R13`) | Used on checklist step `Fail` to capture the rendered canvas without `java.awt.Robot`. |
| Hub compliance gates | `scripts/preflight.sh:34-312`, `template/core/src/test/java/__PKGPATH__/HubRulesTest.java:26-109`, `docs/runelite/hub-rules.md:100-128` | Hub-bound plugins and the `DevKitBridge` module must pass these (`R01`–`R26`). For the Dev Kit itself they are a voluntary house standard (§5). |

### 1.3 Verified Facts vs. Unverified Assumptions

| Claim / Mechanism | Status | Evidence / Verification Method |
| --- | --- | --- |
| `--developer-mode` loads all `*.jar` in `~/.runelite/sideloaded-plugins/` | **Verified** | `README.md:201` (`PluginManager.java:79, 266-301`). Even `./gradlew run` inside an individual plugin repo loads the sideloaded Dev Kit jar automatically. |
| Each sideloaded/Hub plugin runs in its own `PluginClassLoader` | **Verified** | `README.md:204` (`PluginClassLoader.java`). Static singletons like `DryRun.shared()` do not cross plugin JARs; `PluginMessage` (`Map<String, Object>`) does (`api-traps.md:9-32`). |
| `@PluginDescriptor(developerPlugin = true)` prevents loading in non-dev clients | **Verified** | `PluginManager.java` skips `developerPlugin()` when `!developerMode`. **Board rule 12/10: the Dev Kit sets `developerPlugin = true`** and is never submitted to the Hub, so a normal client cannot load it at all. PR #29's `DevKitPlugin` already does this (read on its branch: `developerPlugin = true`). |
| Guice binds `@Inject @Named("developerMode") boolean developerMode` in `runelite-client` | **Verified** | Bound in `RuneLiteModule` and injected by core plugins (`PartyPlugin`, `ClueScrollPlugin`). Used as a second gate on synthetic `EventBus` injection (defence in depth behind `developerPlugin = true`), and as the gate inside Hub-bound target plugins' `DevKitBridge`. |
| `import java.nio.charset.StandardCharsets` in `src/main` triggers StayPoint / Hub `R02` file-I/O flag | **Verified** | Caught live in `RUNELITE-437` (`task-ba9c33de`, `LampCatalogue.java:10`) and `runelite/plugin-hub#20149` (`docs/runelite/hub-rules.md:103, 137`). Use `"UTF-8"` charset names in `src/main`. |
| Exact method signatures on `net.runelite.client.util.Filepath.Chooser` in `runelite-client` 1.13.6 | **Unverified (check at T1 start)** | `Filepath.Chooser` is confirmed in `example-plugin/AGENTS.md:42` and `hub-rules.md:103, 212` as the mandatory replacement for `JFileChooser`, but exact static/builder method names must be inspected via `javap -cp <gradle-cache>/client-1.13.6.jar net.runelite.client.util.Filepath\$Chooser` at the start of Build Task T1. |

---

## 2. Plugin Shape, Modes & Cross-Plugin Connection

### 2.1 One Standalone Dev-Only Plugin, Sideload Only

* **Home:** the `devkit/` Gradle module in `runelite-plugin-dev`, package `com.vinnyvangogh.devkit` (PR #29). Built and sideloaded by `scripts/dev-loader.sh`. No separate plugin repo, no `new-plugin.sh` scaffold: the host already exists in #29 and T1 extends it.
* **Display Name:** `Dev Kit` (replaces `Scenarios (dev)`)
* **Descriptor (as in PR #29):**
  ```java
  @PluginDescriptor(
      name = "Dev Kit",
      internalName = "runelite-devkit",
      description = "QA checklists with 10s local event capture on failure, plus developer scenario injection",
      tags = {"developer", "testing", "checklist", "qa", "scenarios", "debug"},
      developerPlugin = true
  )
  ```
* **Why `developerPlugin = true` IS set (Board rule 2026-12-10):** `PluginManager` skips a `developerPlugin` entirely unless the client runs with `--developer-mode`, so the Dev Kit cannot load in a normal player's client. That is the point: it injects synthetic events and records local game state, which belongs only on our dev machines. It is **never submitted to the Plugin Hub** (a Hub plugin must load for standard users, so the two are incompatible). Testers get it from `scripts/dev-loader.sh` / the shared sideload folder, not from the Hub.
* **Mode safety:**
  * **Both modes (Checklists + Failure Recorder + Scenarios):** only ever run under `--developer-mode`, because the descriptor flag stops the plugin loading otherwise. No Hub client ever sees the Scenarios tab, so the old "banner when `developerMode == false`" fallback is dropped.
  * **Defence in depth:** the host still reads `@Inject @Named("developerMode") boolean developerMode` and refuses to post synthetic events if it is `false` (T-ADV-4 stays as a regression test). The gate that matters most now sits in the **target plugins' `DevKitBridge`** (§2.3), because those plugins *can* reach the Hub.

### 2.2 Sidebar Layout (225 px Width Budget)

```
+-----------------------------------+
| Dev Kit                           |
| Target: [ GIM Utilities       v ] |
| [ ] Dry run outputs  (dev mode)   |
| [  Checklists  ] [  Scenarios   ] |
+-----------------------------------+
| (Checklists Mode)                 |
| [ GIM Storage Smoke (4/7)     v ] |
| [Paste] [File] [Export] [Reset]   |
| Tag: [ All v ]  Rec: 10s (142 ev) |
| [ Record ] [ Stop ] [ Recordings ]|
| --------------------------------- |
| [✓] 1. Open group storage         |
| [✗] 2. Deposit 100 sharks         |
|     Expect: Net +100 shown        |
|     Note: "Count stayed at 0"     |
|     Saved: step-2-fail.png/.json  |
| [ ] 3. Close storage -> webhook   |
|     [Pass] [Fail (10s)] [Skip]    |
+-----------------------------------+
| Recent local actions (collapsible)|
| -0.8s Menu: Deposit-All -> Shark  |
| -0.6s Container 516: +100 Shark   |
+-----------------------------------+
```

All button rows use `GridLayout(1, 4, 3, 3)` or `GridLayout(2, 2, 4, 4)` with `Insets(2, 2, 2, 2)` (`LESSONS.md` #16) so labels never truncate to `"Ex..."` at RuneLite's fixed 225 px sidebar width.

### 2.3 How Target Plugins Connect: Two-Tier Hybrid (`PrivateBus` + `PluginMessage`)

```mermaid
flowchart TD
    PDK["Plugin Dev Kit (PluginClassLoader A)"]
    EB["Client EventBus (runelite-client)"]
    PB["PrivateBus (new EventBus())"]
    P1["Any Plugin — Zero Hooks (e.g. Third-Party Hub Plugin)"]
    P2["Cooperating Plugin + DevKitBridge (e.g. GIM Utilities, ClassLoader B)"]

    EB -->|"Local player game events"| PDK
    PDK -->|"Tier 1: Core events (Chat, Stat, Container, Varbit, Widget)"| PB
    PB -->|"@Subscribe methods on Plugin class"| P1
    PDK <-->|"Tier 2: PluginMessage ('devkit')"| EB
    EB <-->|"Custom kinds, child subscribers, DryRun, logs, state probes"| P2
```

#### Tier 1 — Zero-Modification `PrivateBus` (Works with Any Plugin)
* `DevKitPlugin` populates the **Target** dropdown via `@Inject PluginManager` (`pluginManager.getPlugins()`, displaying `Plugin#getName()`—public API, zero reflection).
* When a scenario fires core RuneLite events (`chat`, `stat`, `container`, `varbit`, `varp`, `widgetLoaded`, `widgetClosed`, `userPart`) with **Target = `<Plugin>`**, `DevKitPlugin` posts them on `clientThread` to a dedicated `new EventBus()` with only that `Plugin` instance registered (`PrivateBus.java:38-45`).
* **Limitation:** `PrivateBus` only reaches `@Subscribe` methods declared on the `Plugin` subclass itself—not helper services the plugin separately passed to `eventBus.register(...)` (such as `GroupIronmanPlugin.java:154` registering `GroupService`), nor plugin-private event classes (`GimEventKinds.java:35-39`). Tier 2 solves both cleanly.

#### Tier 2 — `PluginMessage` Protocol (`namespace = "devkit"`)
Because each sideloaded or Hub plugin runs in an isolated `PluginClassLoader`, custom classes and static singletons (`DryRun.shared()`) cannot cross JAR boundaries without reflection (which is an automatic Hub rejection, `R06`). Instead, cooperating plugins include a ~60-line `DevKitBridge` subscriber using `net.runelite.client.events.PluginMessage` with plain `Map<String, Object>` payloads (`String`, `Number`, `Boolean`, `List`, `Map` only):

| Message `name` | Direction | Payload Keys (`Map<String, Object>`) | Purpose |
| --- | --- | --- | --- |
| `discover` | Dev Kit → All | `version` (`1`) | Broadcast on `DevKitPlugin.startUp()` and *Reload*; invites loaded bridges to announce capabilities. |
| `register` | Target → Dev Kit | `plugin` (slug), `displayName`, `configGroup`, `kinds` (`List<Map>` of `{kind, fields, example}`), `probes` (`List<String>`), `supportsDryRun` (`Boolean`) | Registers plugin-specific scenario kinds (merged into the *Kinds* reference and validator for that target) and named state probes. |
| `fire-step` | Dev Kit → Target | `target` (slug), `kind` (`String`), `fields` (`Map<String, Object>`), `dryRun` (`Boolean`) | Delivers either a custom kind (e.g. `groupEvent`) OR forwards a core event into child subscribers (`GroupService`) inside the target plugin's own classloader. |
| `dry-run` | Dev Kit → Target | `target` (slug or `"*"`), `enabled` (`Boolean`) | Flips the target plugin's local `DryRun` switch on or off. |
| `dry-run-skipped` | Target → Dev Kit | `plugin` (slug), `output` (`"Discord webhook"`), `summary` (`String`) | Appends `"dry run: Discord webhook not sent: ..."` to the Dev Kit log and 10 s recorder. |
| `log` | Target → Dev Kit | `plugin` (slug), `source` (`"plugin"` \| `"overlay"`), `level` (`"DEBUG"` \| `"WARN"`), `message` (`String`) | Feeds structured plugin state transitions and overlay readout summaries into the 10 s failure ring buffer. |
| `probe-request` | Dev Kit → Target | `target` (slug), `requestId` (`String`) | Sent synchronously on `clientThread` when a checklist step is marked `Fail` (or when checking structured `expect.probe`). |
| `probe-response` | Target → Dev Kit | `plugin` (slug), `requestId` (`String`), `probes` (`Map<String, List<String>>`) | Returns current tick-snapshot / overlay lines (matching `Scenario.Expect.probe`) to attach to the failure bundle. |

> **Security & Threat Model (`DevKitBridge` in `src/main`):**  
> Putting `DevKitBridge` (~60 lines, `<800` tokens) in `src/main` means sideloaded JARs built by `scripts/dev-loader.sh` (`./gradlew jar`) work with Plugin Dev Kit out of the box. To prevent a malicious third-party Hub plugin from posting `PluginMessage("devkit", "fire-step")` in a regular player's client (which could otherwise spoof fake Twisted Bow webhooks to a user's Discord), **`DevKitBridge` MUST gate `fire-step` and `dry-run` on `@Inject @Named("developerMode") boolean developerMode`** (`if (!developerMode) return;`). Read-only `log` / `probe-response` emissions carry no secrets and scrub RSNs.

---

## 3. Checklists Mode: JSON Schema, Multi-Chunk Paste, File Load & Export

### 3.1 Checklist JSON Schema (`devkit.checklist/v1`)

```json
{
  "schema": "devkit.checklist/v1",
  "id": "bank-views-grouped-smoke",
  "title": "Bank Views: Grouped Views & Tag Export",
  "targetPlugin": "bank-views",
  "description": "Verify grouped bank tabs, search clipping, and Bank Tag Layout export.",
  "tags": ["bank", "ui", "smoke"],
  "steps": [
    {
      "id": "bv-01",
      "text": "Open the bank and click the 'By Value' view button in the top bar.",
      "expect": "Items sort highest stack value first; no Withdraw menu actions are added or altered.",
      "tags": ["bank", "overlay"]
    },
    {
      "id": "bv-02",
      "text": "Click 'Export Setup to Bank Tag' on an existing custom setup.",
      "expect": {
        "text": "Prompt offers Overwrite / Rename / Cancel; layout grid uses 8 columns.",
        "events": ["WidgetLoaded(12)"],
        "probe": { "name": "activeView", "contains": "By Value" }
      },
      "tags": ["export", "bank-tags"],
      "scenario": "01-bank-visit"
    }
  ]
}
```

#### Field Specification

| Field | Required | Type | Validation & Behavior |
| --- | --- | --- | --- |
| `schema` | Optional | `String` | Defaults to `"devkit.checklist/v1"`; refuses unknown major versions with a clear message. |
| `id` | **Yes** | `String` | Slug (`[a-z0-9][a-z0-9-_]{0,63}`); used as filename (`<id>.json`) and result folder key. |
| `title` | **Yes** | `String` | Non-empty display title shown in the checklist dropdown. |
| `targetPlugin` | **Yes** | `String` | Plugin slug (`"gim-utilities"`), display name (`"GIM Utilities"`), or `"*"` (any plugin). Auto-selects the Target dropdown when loaded. |
| `description` | Optional | `String` | Shown in a 2-line header summary above the step list. |
| `tags` | Optional | `List<String>` | Checklist-level tags merged into the tag filter dropdown. |
| `steps` | **Yes** | `List<Step>` | Non-empty list (`1..200` steps). |
| `steps[].id` | **Yes** | `String` | Unique within the checklist (`"bv-01"`, `"1"`, etc.). |
| `steps[].text` | **Yes** | `String` | Action the human tester performs in-game. |
| `steps[].expect` | **Yes** | `String` or `Object` | Either a plain human-readable expectation string, or `{ "text": "...", "events": ["..."], "probe": {"name": "...", "contains"\|"absent"\|"count": ...} }`. When `events` or `probe` is present, the UI shows a subtle live badge (`seen` / `not seen in last 10s`) so the tester immediately sees whether the game fired what they saw on screen. |
| `steps[].tags` | Optional | `List<String>` | Per-step tags (`["pvp", "bank", "regression"]`) for filtering visible steps. |
| `steps[].scenario` | Optional | `String` | Shows a small `Seed` button (the whole Dev Kit only loads under `--developer-mode`) on the step that runs the named Scenario to set up state before manual verification. |

### 3.2 Multi-Chunk Clipboard Paste (`ChecklistChunkParser`)

AI assistants, PR bodies, and StayPoint Ship Review comments routinely output **several JSON checklists in a single message**—either back-to-back, inside a JSON array, or wrapped in multiple Markdown code fences. Clicking **Paste** reads `Toolkit.getDefaultToolkit().getSystemClipboard()` (or opens a paste dialog if clipboard access fails) and runs `ChecklistChunkParser.parseAll(String raw)`:

1. **Markdown Fence Extraction (if ```` ``` ```` is present):** Extracts the contents of every ```` ```json ... ``` ```` (and untagged ```` ``` ... ``` ```` whose trimmed body starts with `{` or `[`), ignoring surrounding prose headings. If no fences exist, scans the entire input string.
2. **Top-Level JSON Value Splitting:** Within each segment, a character-level JSON framing scanner (tracking `{}` / `[]` depth while respecting `"..."` string literals and `\"` / `\\` escapes, zero regex recursion) slices sequential root values:
   * `{...}\n{...}` (concatenated / NDJSON objects) → *N* checklist chunks.
   * `[{...}, {...}]` (top-level JSON array) → unwraps each element as a checklist chunk.
   * `{"checklists": [{...}, {...}]}` (envelope object) → unwraps `checklists` array.
3. **All-or-Nothing Validation:** Every extracted chunk is validated before any checklist is saved. Errors pinpoint both chunk and step:  
   `chunk 2 ("gim-deaths"), step 3 ("d-03"): missing required field 'expect'`.
4. **Persistence & Deduplication:** Validated checklists are saved atomically to `.runelite/plugin-data/devkit/checklists/<id>.json` and added to the picker (`"Imported 3 checklists (19 steps total)."`). Re-pasting an existing `id` updates step definitions while preserving `PASSED`/`FAILED` marks on unchanged step IDs (with a *Reset marks* button beside the picker).

### 3.3 Loading from File & Exporting Results (`JSON` + `Markdown`)

* **Load from File:** Uses `Filepath.Chooser` (never `JFileChooser`, `R02`) to import `.json` or `.md` files containing one or more checklist chunks.
* **Auto-Saved Progress:** Checking `Pass`, `Fail`, or `Skip` persists current run state to `.runelite/plugin-data/devkit/results/<checklist-id>/latest.json` off the client thread so restarting the client mid-session keeps every mark and note.
* **Export Formats (Saved to Disk + One-Click Copy to Clipboard):**
  1. **`results.json` (`devkit.results/v1`):** Machine-readable summary (`checklistId`, `title`, `targetPlugin`, `pluginVersion`, `runeliteVersion`, `startedAt`, `completedAt`, `counts: {passed, failed, skipped, untested}`, per-step status, tester note, screenshot relative filename, probe results, and the full 10 s `events` array for every failed step).
  2. **`results.md`:** Ready to paste directly into a StayPoint task comment or GitHub issue:
     ```markdown
     ## QA Checklist Report: Bank Views — Grouped Views & Tag Export (`bank-views`)
     - **Result:** 5 passed, 1 failed, 0 skipped (RuneLite 1.13.6 · 2026-11-19T22:10:00Z)

     | Step | Status | Note |
     | --- | --- | --- |
     | `bv-01` Open bank & click 'By Value' | PASS | — |
     | `bv-02` Export Setup to Bank Tag | **FAIL** | Count stayed at 0 after deposit |

     ### Failed Step `bv-02` — Last 10.0s Event Trace (Local Player Only)
     - **Screenshot:** `results/bank-views-grouped-smoke/bv-02-fail.png`
     - `T-2.41s` `[tick 418]` `WidgetLoaded` group=`12` (`BANKMAIN`)
     - `T-0.82s` `[tick 421]` `MenuOptionClicked` option=`Deposit-All` target=`Shark` action=`CC_OP`
     - `T-0.60s` `[tick 421]` `ItemContainerChanged` container=`516` (`LOOTING_BAG`): `+100x Shark (385)`
     - `T-0.58s` `[tick 421]` `PluginLog` (`bank-views/overlay`): `activeView=BY_VALUE items=0`
     ```

---

## 4. Recorder: 10-Second Ring Buffer, Failure Snapshot & Privacy

### 4.1 Ring Buffer Architecture & Memory Bound

* **Window & Capacity:** Configurable `@ConfigItem` `windowSeconds` (default `10`, `@Range(min = 3, max = 30)`) backed by a pre-allocated circular array `RecordedEvent[2048]` (`MAX_ENTRIES = 2048`, worst-case memory `< 450 KB`).
* **Eviction:** Events older than `nowNanos - windowNanos` are filtered out on snapshot read, and writes overwrite the oldest slot in `O(1)` with zero collection resizing.
* **Threading:** Game event subscribers run on RuneLite's client thread and write pre-scrubbed immutable `RecordedEvent` records under a lightweight lock (uncontended except on the rare click of `Fail` or UI refresh). Zero work runs per frame (`Overlay.render()` is not used).
* **Login Baseline Coalescing (`LESSONS.md` #8):** Logging in, hopping worlds, or switching profiles replays ~400 varbits and 23 `StatChanged` events in 1–2 ticks. A `LoginBaselineGate` (`GameState != LOGGED_IN`, account-hash change, `RuneScapeProfileChanged`, plus 2 settle ticks) coalesces login-sync bursts into a single summary entry (`LoginSyncBaseline: 23 stats, 418 varbits seeded`) so a world hop never evicts real pre-hop events or floods the failure trace.

### 4.2 Captured Event Streams (Local Player Only)

| Stream | RuneLite Event / Hook | Local-Player & Privacy Filter | Recorded Fields |
| --- | --- | --- | --- |
| **Chat messages** | `ChatMessage` | **Drops all human chat** (`PUBLICCHAT`, `MODCHAT`, `PRIVATECHAT`, `PRIVATESOUT`, `FRIENDSCHAT`, `CLAN_CHAT`, `CLAN_GIM_CHAT`, `TRADE`). Records only game/engine/plugin messages (`GAMEMESSAGE`, `SPAM`, `ENGINE`, `CONSOLE`, `MESBOX`, `DIALOG`, `*_EXAMINE`, system broadcasts) with RSNs scrubbed. | `type`, scrubbed `message` |
| **Varbit / Varp** | `VarbitChanged` | Local player state by definition; coalesced during login sync. | `varbitId`, `varpId`, `oldValue -> newValue` (via compact `int -> int` delta map) |
| **Skill stats** | `StatChanged` | Local player state by definition; coalesced during login sync. | `skill`, `level`, `boostedLevel`, `xp`, `xpDelta` |
| **Item containers** | `ItemContainerChanged` | Local player containers (`INVENTORY`, `EQUIPMENT`, `BANK`, `LOOTING_BAG`, `INV_GROUP_TEMP`). Computes **item delta** against previous snapshot instead of dumping 800 bank slots. | `containerId` (+ constant name), `added` (`+qty item`), `removed` (`-qty item`), `totalSlots` |
| **Animations** | `AnimationChanged` | **Hard gate:** `if (e.getActor() != client.getLocalPlayer()) return;` — never records NPC, boss, or other players' animations. | `oldAnimId -> newAnimId` |
| **Hitsplats** | `HitsplatApplied` | **Hard gate:** `if (e.getActor() != client.getLocalPlayer()) return;` — never records PvP targets or NPCs. | `hitsplatType`, `amount`, `isMine` |
| **Widgets** | `WidgetLoaded`, `WidgetClosed` | Local client UI groups only. | `opened` \| `closed`, `groupId` (+ `InterfaceID` name where known) |
| **Menu clicks** | `MenuOptionClicked` | Fired only for the local player's clicks. If `MenuAction` targets a player (`PLAYER_*_OPTION`, `WIDGET_TARGET_ON_PLAYER`, `RUNELITE_PLAYER`), replaces `menuTarget` with `"<other-player>"`. Strips `<col=...>` tags. | `menuOption`, scrubbed `menuTarget`, `menuAction`, `id`, `param0`, `param1` |
| **Plugin & overlay logs** | `PluginMessage` (`devkit` / `log`, `dry-run-skipped`, `probe-response`) | Accepted from target plugin; RSN scrubber applied to message text. | `plugin`, `source` (`plugin` \| `overlay`), `level`, scrubbed `message` |
| **Target config changes** | `ConfigChanged` | Filtered to target plugin's `@ConfigGroup` (`"devkit"` + selected target). **Redacts values** for any key matching `(?i).*(webhook\|token\|secret\|password\|key\|auth\|url).*`. | `group`, `key`, `value` (or `"<redacted>"`) |

### 4.3 Exact `Fail` Snapshot Sequence

When the user clicks **`Fail`** on checklist step `S`:

1. **Freeze Ring Buffer (`T = 0 ms`, EDT → `clientThread.invokeLater`):** Copies all `RecordedEvent` entries within `[now - windowSeconds, now]` into an immutable `List<RecordedEvent>` immediately, before the user spends 15 seconds typing their note.
2. **Collect Target Probes (`clientThread`):** Posts `PluginMessage("devkit", "probe-request", ...)` so a cooperating target plugin synchronously returns its current overlay/model readout (`probe-response`).
3. **Capture Canvas Screenshot (`DrawManager.requestNextFrameListener`):** Registers a one-shot listener on `@Inject DrawManager` (`hub-rules.md` R13, PR `#16665`—never `java.awt.Robot`). On the rendered `Image` callback:
   * Copies onto a `BufferedImage` and paints a solid dark mask rectangle over the bottom-left chatbox input line where RuneLite renders `<LocalRSN>: *` (`LESSONS.md` #7 privacy protection), then hands the image to `@Inject ScheduledExecutorService`.
4. **Attach Tester Note & Write Bundle Off-Thread (`ScheduledExecutorService`):**
   * Opens an inline `Note` text field right inside step `S`'s card (non-modal, so the game client never freezes).
   * Writes `<step-id>-fail.png` (`ImageIO.write(img, "png", filepath.openOutputStream())`), `<step-id>-fail.json`, and refreshes `results.json` + `results.md` atomically (`createTempFile` + `moveTo`) inside `.runelite/plugin-data/devkit/results/<checklist-id>/`.

### 4.4 Privacy & Zero-Exfiltration Invariants

1. **Local Player Only:** `Actor` events (`AnimationChanged`, `HitsplatApplied`) drop every non-local actor at line 1 of the `@Subscribe` handler.
2. **Name Scrubbing (`RsnScrubber`):**
   * Replaces `client.getLocalPlayer().getName()` (both space and `\u00A0` non-breaking space variants, case-insensitively) in every recorded string with `"GIM1"` (`<local-player>`) (`LESSONS.md` #7).
   * Replaces any player target in `MenuOptionClicked` and any RSN prefix in system broadcast messages with `"<other-player>"`.
   * Drops all human chat channels (`PUBLICCHAT`, `PRIVATECHAT`, `CLAN_CHAT`, etc.) completely.
3. **Zero Network Surface:** `DevKitPlugin` declares **zero** `OkHttpClient`, `WSClient`, or `PartyService` fields. Nothing is ever transmitted anywhere.

### 4.5 Record / Stop and Background Recordings (Board amendment, 2026-12-10)

> **Board decision (12/10):** manual Record/Stop buttons (capture any length; the 10 s buffer still dumps on **Fail**), **and** always record everything in the background. Keep it small: compressed (zip, or rows in a small SQLite file), never big raw files. Keep only the last N recordings, a setting from 10 to 30 (default 30), oldest pruned automatically, so the tester can look back at something they did without redoing it.

#### 4.5.1 Model: one recorder, three ways to cut a recording

The recorder in §4.1–§4.4 is unchanged: the same event streams, the same local-player filters, the same `RsnScrubber`, the same `LoginBaselineGate`. What changes is what happens to events after they are scrubbed. Every scrubbed `RecordedEvent` is appended to **two** sinks:

| Sink | Lifetime | Purpose |
| --- | --- | --- |
| **10 s ring buffer** (`EventRingBuffer`, §4.1) | In memory, last `windowSeconds` | **Fail** snapshot (§4.3). Unchanged. |
| **`RecordingWriter`** (new) | On disk, compressed, bounded | Background recording and manual Record/Stop. |

| Recording kind | Started by | Ended by | Name |
| --- | --- | --- | --- |
| **Background** | Plugin start / login (automatic, on by default) | Rolls to a new recording at login, world hop, logout, or every `SEGMENT_MINUTES` (**15**, constant, not a config key) | `bg-<yyyyMMdd-HHmmss>` |
| **Manual** | **Record** button | **Stop** button, logout, or the per-recording size cap | `man-<yyyyMMdd-HHmmss>` (+ optional tester label) |

* A manual recording runs **alongside** the background one: pressing Record never interrupts the background stream, and pressing Fail still freezes the 10 s buffer exactly as in §4.3.
* **Record** while already recording is a no-op (button disabled). **Stop** with nothing recording is a no-op. Both states show in the sidebar (`● REC 02:14`).
* A **Fail** while a manual or background recording is open writes a `fail` marker event (`stepId`, `T`) into that recording, so a bundle can point at "the surrounding minutes" without copying them.
* **Recordings** button opens an inline list (newest first: kind, start time, length, size, event count). Per row: **Copy summary** (Markdown to clipboard) and **Delete**. **Export** copies the scrubbed JSON for that recording through `Filepath.Chooser` (§3.3). Nothing opens the OS file manager (R07).

#### 4.5.2 Storage format: compressed, small, no new dependency

| Option | Verdict |
| --- | --- |
| **One `GZIPOutputStream` NDJSON file per recording** (`recordings/<name>.ndjson.gz`, `java.util.zip` + `Filepath.openOutputStream()`) | **Recommended.** Zero dependencies, appendable while recording (events are batched and flushed every ~2 s, with the gzip stream finished on roll/stop), trivially prunable (delete one file), trivially exportable. JSON events compress roughly 10–20x. |
| Rows in one small SQLite file | Not chosen. Needs a JDBC driver on the Dev Kit's classpath (a new dependency to verify and keep working in the dev app, and a file format the bridges cannot reuse) for no gain at this scale. Revisit only if browsing by query becomes a real need. |
| Raw JSON / one big text log | Rejected by the Board ("never big raw files"). |

*Unverified (check at T3 start):* that `java.util.zip.GZIPOutputStream` over a `Filepath` stream follows the house standard (`R02` style: no `java.nio.*`; `java.util.zip` is not `java.nio`). Advisory only, since the Hub bot never scans the Dev Kit. Fallback: `ZipOutputStream`, same package. Neither needs `java.nio`.

**Hard size bounds (so "always on" can never fill a disk):**

| Bound | Value | On breach |
| --- | --- | --- |
| Events per second written | Coalesced: identical consecutive `VarbitChanged` / `StatChanged` / container deltas merge; login-sync bursts collapse via `LoginBaselineGate` | Excess dropped, counted in a `dropped` field on the recording footer |
| Uncompressed bytes per recording | 8 MB (`MAX_RECORDING_BYTES`) | Recording closes cleanly and rolls to a new one (background) or stops (manual) with a sidebar notice |
| Total on disk | `maxRecordings` files × 8 MB cap worst case, typically a few hundred KB each | Oldest pruned first |

#### 4.5.3 Retention: last N, oldest pruned

* New `@ConfigItem` **`maxRecordings`**: `@Range(min = 10, max = 30)`, **default 30** (Board). Values outside the range are clamped on read.
* Pruning runs off the client thread (`ScheduledExecutorService`) after every roll/stop and at startup: list `recordings/`, sort by start time, delete oldest until `count <= maxRecordings`. A recording currently being written is never pruned. Manual and background recordings share the one limit (the Board said "the last N recordings").
* Lowering the setting prunes immediately on the next roll. Raising it never recreates deleted ones.
* New `@ConfigItem` **`backgroundRecording`** (boolean, default **true**) as a master off switch. This is an agent addition: the Board said "always record", the default honours that, and the switch exists so a tester can stop writing to disk without uninstalling. Flagged for the Board in §8.

#### 4.5.4 Privacy and compliance consequences

* Everything written to a recording has already passed the §4.2 filters and §4.4 scrubbing, so a recording holds only what the 10 s buffer could hold: local-player events, no human chat, no other players, redacted config secrets. **No raw event is ever written before scrubbing.**
* Background recordings persist longer than the 10 s window, so the §5.1 row 2 reasoning ("post-hoc on manual `Fail` click") no longer covers them alone. The replacement argument: recordings are local-player-only (R23), contain no NPC/boss data (R22), are never shown live (the sidebar summary and the **Recordings** list show counts and metadata; per-event contents appear only on **Export/Copy summary** or in `developerMode`), and are never transmitted (R09/R15). Because the Dev Kit is dev-only, these rules are the Jagex-guideline and privacy floor rather than a Hub gate. Still re-run `runelite-compliance` at T3 start and record the verdict in §5.1 row 2 of this doc *before* any recorder code (see §6.2 T3).
* Retention is bounded (N files, 8 MB each) and the tester can **Delete** any recording or turn background recording off.
* Recordings never leave `plugin-data/devkit/recordings/` unless the tester presses **Export / Copy**.

---

## 5. Compliance (`runelite-compliance` Phase 0 Verdict)

> **Amended 2026-12-10 (Board rule: DEV-ONLY, never on the Hub).** The Dev Kit is `developerPlugin = true` and is never submitted to the Plugin Hub, so the Hub bot rules (`R01`–`R26`, `hub-rules.md`) and the 200k-token limit do **not gate the Dev Kit itself**. What still binds, and what the verdicts below rely on:
> 1. **Jagex's Third-Party Client Guidelines** (no input automation, no game-input replay; account safety) apply to any client plugin, Hub or not.
> 2. **No reflection, no subprocesses, no network, local-player-only data, RSN scrubbing.** These stay because they protect our testers and keep recordings shareable, not because a bot checks them.
> 3. **The target plugins' `DevKitBridge` code is different.** It lives in plugins that *do* ship to the Hub, so it must stay Hub-clean (`PluginMessage` only, `developerMode`-gated, tiny token cost; §2.3, §6).
>
> The Hub-specific rows and tables below are kept as the design record and as a **voluntary house standard** for the Dev Kit (Filepath-only I/O, injected `Gson`, no `java.nio.*`): we keep it cheaply so the template modules (§6, T4) can be copied into Hub plugins unchanged. Where a rule is marked "Hub" it is advisory for the Dev Kit.

> *Using `runelite-compliance` to check the Dev Kit against Jagex's Third-Party Client Guidelines, RuneLite's Rejected-or-Rolled-Back-Features wiki, and `docs/runelite/hub-rules.md` (`R01`–`R26`).*

### 5.1 Feature-by-Feature Verdicts (Information Given to the Player)

| Feature (Stated as Information Given to the Player) | Nearest Rule | Base-Client / Hub Precedent & Closed-PR Evidence | Verdict |
| --- | --- | --- | --- |
| **1. Interactive QA checklist:** Shows the player a user-supplied list of test steps and records Pass/Fail/Skip + notes locally. | Content Restrictions ("No plugins that use player-provided IDs for their entire functionality") | **Base client:** `NotesPlugin` (free-form local text). **Accepted Hub:** *Tasks Tracker*, *Inventory Setups* (clipboard/file JSON import & export). Checklist steps are human prose, not raw NPC/Object IDs unlocking banned combat indicators. | **Allowed, with precedent** |
| **2. Post-hoc 10 s local-player event dump on step failure:** Writes the local player's own recent stats, container diffs, widget group opens, own animations/hitsplats, own menu clicks, and varbits to a local JSON/Markdown file when the player clicks *Fail*. | Boss & Combat (`R22`: no attack counters, no NPC focus, no live sound/mechanic feeds — PR `#18141`); PvP (`R23`: no target scouting) | **Base client:** `DevToolsPlugin` (developer mode), `LootTrackerPlugin`, `XpTrackerPlugin`. **Accepted Hub:** *Supplies Tracker*. **Closed PR boundary (`#18141`):** Maintainers rejected a *live real-time combat sound-ID feed* during fights. By recording **only local-player actors** (`actor == getLocalPlayer()`), dropping NPC animations/targets, and dumping raw varbits **post-hoc on manual `Fail` click** (live sidebar preview shows only high-level local actions unless `developerMode == true`), the player gains zero real-time boss or PvP information. | **Restricted → Allowed in this narrower form.** *Amended 12/10: always-on background recordings (§4.5) widen this row from "10 s on Fail" to "last N recordings kept on disk". Verdict is **unconfirmed** until `runelite-compliance` is re-run at T3 start and the result written into this row; §4.5.4 holds the argument. The Dev Kit never goes to the Hub, so "Allowed" here means "inside the Jagex guidelines and our privacy floor", not "would pass Hub review".* |
| **3. Failure screenshot saved to plugin data folder:** Captures the game canvas frame when *Fail* is clicked and writes a PNG with chatbox RSN masked. | Input/Robot (`R13`: no `java.awt.Robot` — PR `#16665`); File I/O (`R02`: cannot create `.runelite/screenshots` manually — PR `#16779`) | **Base client:** `ScreenshotPlugin` / `DrawManager.requestNextFrameListener`. **Maintainer guidance (`#16665`, `#16779`, `#20537`):** Use `DrawManager.requestNextFrameListener` and write via `Plugin.getPluginDirectory()` (`Filepath`) or `ImageCapture.saveScreenshot`. Writing `<step>-fail.png` inside `getPluginDirectory()` keeps the bundle self-contained and 100% `Filepath`-sandboxed. | **Allowed, with precedent** |
| **4. Scenarios synthetic event driver (`PrivateBus` + `PluginMessage`):** Posts synthetic `ChatMessage` / `StatChanged` / `ItemContainerChanged` / `PluginMessage` events to exercise a plugin under test. | Reflection (`R06`); Input automation (`R13`/`R24`); Data integrity with 3rd-party Hub trackers | **Base client:** `EventBus.register` / `PluginMessage` (`runelite-client`). **Accepted Hub:** *Shortest Path* (`PluginMessage` receiver). **Safeguard:** the host is `developerPlugin = true`, so it cannot load in a normal client, and it is additionally gated on `@Inject @Named("developerMode") boolean developerMode` so synthetic `ChatMessage`/`StatChanged` events can **never** fire in a normal client and spoof fake drops/levels into *Dink*, *Loot Tracker*, or *Wise Old Man*; sends zero game input to Jagex servers. | **Restricted → Allowed, dev-only (`developerPlugin = true` + `developerMode` gate)** |
| **5. Multi-chunk JSON clipboard paste & file import/export:** Reads checklists/scenarios from system clipboard or `Filepath.Chooser` and exports Markdown/JSON reports. | Autotyping (`R24`: never insert into game chatbox); File I/O (`R02`: `Filepath.Chooser`, no `Desktop.open` — PR `#18722`) | **Accepted Hub:** *Inventory Setups*, *Bank Tag Layouts* (clipboard JSON import/export); `example-plugin/AGENTS.md:42` (`Filepath.Chooser`). Never opens OS Explorer (`Desktop.open` / `LinkBrowser.open` banned per `R07`). | **Allowed, with precedent** |

### 5.2 Deliberately Not Built (Recorded Cuts)

| Cut Idea | Rule Violated | Why It Stays Out |
| --- | --- | --- |
| Recording NPC/boss animations, projectiles, sound IDs, or which player an NPC is targeting | `R22` (`AGENTS.md` Boss & Combat; PR `#18141`) | Turns a QA logger into a boss-mechanic / prayer-switch helper. |
| Recording other players' names, gear, animations, hitsplats, or public/clan chat | `R23` (`AGENTS.md` PvP & Data Privacy) | Local fight/player logs still count as PvP target scouting (`forbidden-features.md:117-119`). |
| Replaying recorded `MenuOptionClicked` or keyboard/mouse inputs to "auto-run" a checklist | `R13`, `R24` (Jagex Macro Guidelines) | Input automation is an account-ban risk under Jagex's guidelines (and an instant rejection for any plugin that tried to ship it), dev-only or not. |
| Synthetic `EventBus` posting when `developerMode == false` | Integrity / Hub review policy | Prevents spoofing fake drops/levels into live tracking plugins in non-developer clients. |
| "Open results folder" button calling `Desktop.open` or `LinkBrowser.open` | `R07` (`hub-rules.md:108`, PR `#18722`) | Process-execution rule (a Hub bot block for Hub plugins; we keep it for the Dev Kit as house standard); print the relative `plugin-data/devkit/...` path + offer *Copy Markdown/JSON* instead. |
| Auto-uploading failed bundles to GitHub Issues or Discord webhooks | `R09`, `R15` | Zero network calls means zero accidental secret/RSN leaks and nothing leaving the tester's machine. |

### 5.3 Mechanical `src/test` → `src/main` Port Hazards (House Standard in Build Task T1)

*Amended 12/10: dev-only means the Hub bot never scans the Dev Kit, so these are no longer blocking. Do them anyway (cheap, and the code is reused in bridge modules that do reach the Hub), but a miss is not a release blocker.*

The existing `scenarios/` package passed Hub checks only because `HubRulesTest` and `preflight.sh` scan `src/main/java` while `scenarios/` lived in `src/test/java`. Moving `scenarios/` into `devkit/src/main/java` would trip 4 rules **if the Hub bot scanned it (it does not)**. PR #29's `ScenarioLoader` is already a `src/main` rewrite of the loader; T1 checks it against this table rather than redoing it:

| File Today (`src/test`) | Current Code (Fails in `src/main`) | House-Standard `src/main` Fix in `devkit/` | Rule |
| --- | --- | --- | --- |
| `ScenarioParser.java:39`, `ScenarioStore.java:18` | `new Gson()`, `new GsonBuilder()` | `@Inject Gson gson` in `DevKitPlugin`; pass `gson` and `gson.newBuilder().setPrettyPrinting().create()` into parsers/stores. | **R10** (`bot-blocking`) |
| `ScenarioParser.java:13-24, 253-311` | `java.nio.file.Files`, `Paths`, `loader.getResource(dir)`, `JarURLConnection.openConnection()` | Ship a static `src/main/resources/scenarios/index.txt` listing built-in filenames and load each via `DevKitPlugin.class.getResourceAsStream("/scenarios/" + name)`. | **R02, R04, R09** (`bot-blocking`) |
| `ScenarioFiles.java:6`, `ScenarioParser.java:13` | `import java.nio.charset.StandardCharsets;` | Encode/decode UTF-8 via `String.getBytes("UTF-8")` and `ByteArrayOutputStream.toString("UTF-8")`—zero `java.nio.*` imports anywhere in `src/main`. | **R02** (`bot-blocking`) |
| `ScenarioStore.java`, `DevKitStorage.java` | Direct overwrite or `StandardCopyOption` | Use `Filepath` API (`getPluginDirectory().joinSegment(...)`, `createDirectories()`, `openOutputStream()`, `openInputStream()`, `deleteIfExists()`), never `Filepath.Unchecked`. | **R02, R03** (`bot-blocking`) |

### 5.4 Token Budget Estimate (`R05`: `< 200,000` Calibrated Tokens; advisory, the Dev Kit never reaches the Hub bot)

| Package / Subsystem in `src/main/java` | Est. Java LOC | Est. Calibrated Tokens (`chars/4 * 1.145`) |
| --- | --- | --- |
| Core plugin, `@ConfigGroup("devkit")`, Target discovery, `PluginMessage` router | ~350 | ~3,200 |
| Scenarios engine (migrated & Hub-cleaned `CoreKinds`, `EventKinds`, `Fields`, `ScenarioParser`, `ScenarioRun`, `ScenarioStore`, `PrivateBus`, `DryRun`) | ~1,150 | ~10,500 |
| Checklists model, `ChecklistChunkParser` (multi-chunk + Markdown fences), persistence, JSON + Markdown exporter | ~650 | ~5,800 |
| Recorder (`EventRingBuffer`, `LoginBaselineGate`, 8 event subscribers, `RsnScrubber`, `DrawManager` screenshot + chatbox mask) | ~550 | ~4,900 |
| Recordings (§4.5: `RecordingWriter` gzip NDJSON, segment roll, `RecordingStore` prune/list/export, Record/Stop state) | ~300 | ~2,700 |
| Swing UI (`DevKitPanel`, `ChecklistsTab`, `ScenariosTab` — 225 px safe) | ~550 | ~4,800 |
| **Total `devkit/` (`src/main/java`)** | **~3,550 LOC** | **~31,900 tokens (~16% of the 200k Hub reference limit; no limit applies, PR #29 already adds ~3,100 `src/main` LOC for the host and scenarios side, per its file list)** |

*(Bundled scenario/checklist `.json` files in `src/main/resources/`, unit tests in `src/test/`, and `README.md` would count as **0 tokens** toward a Hub bot's 200k limit. Kept only as a size sanity check.)*

---

## 6. Migration Plan for Our 7 Owned Plugins, Effort & Build Tasks

### 6.1 Action Plan Across All 7 Owned Plugins + Toolchain

Once the `devkit/` module (PR #29) is built and sideloaded by `scripts/dev-loader.sh`, its jar in `~/.runelite/sideloaded-plugins/` is loaded by **every** `--developer-mode` `./gradlew run` and `scripts/dev-loader.sh` session. *(Exact `dev-loader.sh` flags and jar name are whatever #29 ships; T1 reads them from the merged script rather than this doc.)*

| # | Repo (`10-plugins-owned/`) | Current Scenarios State (Verified 2026-11-19) | Migration Action | Pending Rollout Task Action |
| --- | --- | --- | --- | --- |
| 1 | **`group-ironman-plugin`** (`GIM Utilities`) | Has older PR #3 `src/test/.../scenarios/` + `GimEventKinds.java` (3 custom kinds) + `GroupService` sub-subscriber + `DiscordSender` webhooks | Remove `ScenariosPlugin`/`ScenarioPanel` UI from `src/test`; add `GimDevKitBridge` (`developerMode`-gated `PluginMessage` forwarding to `GroupService`, 3 custom kinds, `DiscordSender` `DryRun` hook, panel probes) + starter `docs/checklists/gim-smoke.json`. *(Note: GIM is near 200k tokens—keep bridge in `src/test` until `RUNELITE-?` `task-05f5b876` / `task-1cab111b` frees token headroom, or keep `<600` tokens).* | **Cancel / supersede `RUNELITE-435` (`task-6c757d18`)** |
| 2 | **`combat-vitals-plugin`** (`Combat & Skilling Vitals`) | None on `main` (`CombatVitalsPluginTest` loads plugin only) | Zero `src/test` cleanup needed! Add lightweight `VitalsDevKitBridge` (overlay readout probe + voice/alert `DryRun` log) + checklists for Combat card, Gemstone Crab, Pillars, Goals, and Forestry. | **Cancel / supersede `RUNELITE-433` (`task-c6d38143`)** |
| 3 | **`questpath-plugin`** (`Quest Route`) | Merged PR #36 (`58f50664`, `RUNELITE-441`) — 17 `scenarios/*.java` + 3 JSONs in `src/test`; `src/main` is at **~195.8k / 200k tokens** | Delete duplicated `src/test/.../scenarios/` UI classes (~2,100 lines); move 3 Quest Route scenario JSONs + starter checklist JSON to `docs/checklists/`. **Do NOT add any `src/main` bridge** while near 195.8k tokens—Tier 1 `PrivateBus` already handles `StatChanged`, `ItemContainerChanged`, and `VarbitChanged` with 0 `src/main` tokens! | `RUNELITE-441` already merged; replaced by cleanup PR |
| 4 | **`bank-views-plugin`** (`Bank Views`) | Merged PR #12 (`bbab2d7`, `RUNELITE-438`) — 17 `scenarios/*.java` + 11 generic JSONs in `src/test` | Delete `src/test/.../scenarios/` (~2,400 lines) and revert `BankViewsPluginTest` to load `BankViewsPlugin` only; add `docs/checklists/bank-views-smoke.json` (Tier 1 `PrivateBus` covers `BANK` container + `BANKMAIN` widget). | `RUNELITE-438` already merged; replaced by cleanup PR |
| 5 | **`build-guard-plugin`** (`Build Guard`) | Merged PR #10 (`064084a`, `RUNELITE-437`) — 17 `scenarios/*.java` + 11 generic JSONs in `src/test` | Delete `src/test/.../scenarios/` (~2,400 lines) and revert `BuildGuardPluginTest`; add `docs/checklists/build-guard-smoke.json` (Tier 1 `PrivateBus` covers quest/varbit/stat/lamp checks). | `RUNELITE-437` already merged; replaced by cleanup PR |
| 6 | **`return-sets-plugin`** (`Return Sets`) | `main` (`55a0e14d`) is clean; unpushed branch `staypoint/task-7147fca5` has 2,323-line copy | **Do not push/merge `staypoint/task-7147fca5`!** Keep `main` clean; commit the 4 Return Sets scenario JSONs + `docs/checklists/return-sets-smoke.json` instead. | **Cancel / supersede `RUNELITE-439` (`task-7147fca5`)** |
| 7 | **`player-compare-plugin`** (`Player Compare`) | `main` (`c99b399`) is clean (`RUNELITE-440` has 0 commits) | Zero cleanup needed! Add `docs/checklists/player-compare-smoke.json` (1v1 lookup, +3rd player, clan/friends leaderboards). | **Cancel / supersede `RUNELITE-440` (`task-d913ca52`)** |
| — | **`runelite-plugin-dev`** (`template/core` + `scripts/`) | Carries 17 `scenarios/*.java` + 11 JSONs in `template/core/src/test/` | Remove `ScenariosPlugin`/`ScenarioPanel` from `template/core` so newly scaffolded plugins stay lean; add optional `dev-kit-bridge` module to `template/modules/`; update `HubRulesTest` to also catch `java.nio.*` (`StandardCharsets`) and `new Gson` (`R02`/`R10`); ensure `dev-loader.sh` includes the `devkit/` module by default (#29 already adds the build step). | Tracked as Build Task **T4** below |

### 6.2 Build Task Split & Effort Estimates

Total estimated engineering effort: **~10–14 agent turns across 6 focused PRs** (T3 grew by one turn for §4.5; T1 shrank because #29 already ships the host) (~1 day wall-clock with parallel execution after **T1–T3** merge), eliminating ~9,500 lines of pending duplication and removing ~7,000 lines of existing duplication.

| Task | Repo | Depends On | Scope | Effort |
| --- | --- | --- | --- | --- |
| **T1 — Extend the `devkit/` host (PR #29): `PluginMessage` router, `developerMode` gate, house-standard check** | `runelite-plugin-dev` (`devkit/` module, after #29 merges) | PR #29 merged and its tests green | Start from #29's `DevKitPlugin` (`developerPlugin = true`, `MSG_NAMESPACE = "devkit"`); no scaffold. Verify `Filepath.Chooser` via `javap`; check #29's `ScenarioLoader` and storage against §5.3 (house standard, not a Hub gate); implement or confirm the dynamic Target picker (`PluginManager`), Tier 1 `PrivateBus`, Tier 2 `PluginMessage` router (`discover`, `register`, `fire-step`, `dry-run`), and the `developerMode` gate. | Small–Medium (2–3 turns, #29 already covers the host) |
| **T2 — Checklists Mode: Multi-Chunk JSON/Markdown Parser, 225 px UI, File Import & JSON/MD Export** | `runelite-plugin-dev` (`devkit/`) | T1 | Implement `devkit.checklist/v1` model, `ChecklistChunkParser` (concatenated JSON, JSON arrays, Markdown ```` ```json ```` fences), `Filepath.Chooser` file loader, step cards (`Pass` / `Fail` / `Skip` / `Note` / `Seed`), tag filter, auto-saved progress, and clipboard + `Filepath` exporters (`results.json` + `results.md`). | Medium (2–3 turns) |
| **T3 — 10 s Local-Player Failure Recorder, `RsnScrubber` & Masked Screenshot Capture** | `runelite-plugin-dev` (`devkit/`) | T2 | Implement `EventRingBuffer` (`2048` cap, configurable `3..30s` default `10s`), `LoginBaselineGate`, the 8 local-player event subscribers + `ConfigChanged` secret redactor + `PluginMessage` log/probe capture, `RsnScrubber`, and `DrawManager.requestNextFrameListener` PNG capture with chatbox RSN mask; wire to step `Fail` click; run `./gradlew test jar` in `devkit/` + headless Swing UI tests (as #29's `DevKitPanelLayoutTest` does) + README screenshots. **Amended 12/10 (§4.5):** first re-run `runelite-compliance` for background recordings and write the verdict into §5.1 row 2; check `GZIPOutputStream`/`ZipOutputStream` over `Filepath` against the house standard (no `java.nio.*`); then add `RecordingWriter` (gzip NDJSON, 8 MB cap, ~2 s batched flush, 15 min segment roll), `RecordingStore` (list / prune to `maxRecordings` 10–30 default 30 / delete / export), **Record** / **Stop** buttons + `● REC` indicator, **Recordings** list, `fail` marker events, and config keys `maxRecordings` + `backgroundRecording`; tests T-ADV-10..16 and T-HP-6..8 (§7). | Medium–Large (3–4 turns) |
| **T4 — Toolchain & Template Update (`runelite-plugin-dev`)** | `~/Documents/dev/runelite-plugin-dev` | T3 | Remove duplicated `ScenariosPlugin` / `ScenarioPanel` UI from `template/core/src/test`; add optional `template/modules/dev-kit-bridge/` (~60 lines, `developerMode`-gated); tighten `HubRulesTest` for `java.nio.*` (`R02`) and `new Gson` (`R10`); confirm `dev-loader.sh` includes the `devkit/` module by default; update `SCENARIOS.md` and `LESSONS.md`. | Small (2 turns) |
| **T5 — Migrate `Bank Views`, `Build Guard`, `Quest Route`, `Return Sets` & `Player Compare` (Tier 1 + Starter Checklists)** | 5 plugin repos (1 small PR per repo; parallelizable) | T3 | Delete `src/test/.../scenarios/` from `Bank Views`, `Build Guard`, and `Quest Route` (keeping `Quest Route` `src/main` untouched at ~195.8k tokens); supersede `RUNELITE-439` (`Return Sets`) and `RUNELITE-440` (`Player Compare`); add starter `docs/checklists/<slug>-smoke.json` in each repo. | Small (1 turn × 5 repos in parallel) |
| **T6 — Add `DevKitBridge` + Starter Checklists to `GIM Utilities` & `Combat & Skilling Vitals`** | `group-ironman-plugin`, `combat-vitals-plugin` (1 PR each; parallelizable) | T3 | Supersede `RUNELITE-435` & `RUNELITE-433`; remove GIM's old `src/test/.../scenarios/` UI; wire `DevKitBridge` (`GimEventKinds`, `GroupService` forwarding, `DiscordSender` `DryRun`, Vitals overlay probes) + starter checklists. | Small–Medium (2 turns × 2 repos) |

---

## 7. Test Plan (Adversarial & Failure Cases First)

Every test below runs headless (`-Djava.awt.headless=true`, zero `Robot`, zero live client required) in `./gradlew test`:

### 7.1 Adversarial & Privacy Tests (Must Pass Before Happy Path)
1. **T-ADV-1 (Non-local actor leak):** Fire `AnimationChanged` and `HitsplatApplied` for an NPC and for a second `Player` mock (`actor != client.getLocalPlayer()`). Assert **zero** entries are added to `EventRingBuffer`.
2. **T-ADV-2 (Human chat & RSN leak):** Fire `ChatMessage` across `PUBLICCHAT`, `PRIVATECHAT`, `CLAN_CHAT`, `CLAN_GIM_CHAT`, and `TRADE` containing player names, plus a `GAMEMESSAGE` and `MenuOptionClicked` (`PLAYER_SECOND_OPTION` on `"<col=ffffff>EnemyPKer (level-126)"` and local RSN `"Iron\u00A0Vince"`). Assert all human chat channels are dropped, `"EnemyPKer"` never appears anywhere in `results.json` or `results.md` (replaced by `"<other-player>"`), and `"Iron Vince"` / `"Iron\u00A0Vince"` is replaced by `"GIM1"`.
3. **T-ADV-3 (Webhook / secret config leak):** Fire `ConfigChanged(group = "gimutilities", key = "discordWebhookUrl", value = "https://discord.com/api/webhooks/123/secret-token")`. Assert recorded value is `"<redacted>"` and `"secret-token"` appears nowhere in memory or exported files.
4. **T-ADV-4 (`developerMode == false` spoofing guard):** Instantiate `DevKitPlugin` / `ScenariosTab` with `developerMode = false`. Attempt to fire a `Twisted bow` `ChatMessage` scenario to `"All plugins"` and to `"PrivateBus"`. Assert **zero** events are posted to either bus and a clear refusal message is logged.
5. **T-ADV-5 (`DevKitBridge` rogue-plugin guard):** Post `PluginMessage("devkit", "fire-step", ...)` to `DevKitBridge` while `developerMode = false`. Assert the bridge ignores it completely (`0` events dispatched, `DryRun` unchanged).
6. **T-ADV-6 (Path traversal in checklist `id` / step `id`):** Paste a checklist with `"id": "../../etc/evil"` or step `"id": "../escape"`. Assert parser refuses invalid slug characters or sanitizes to `[a-z0-9-_]` and writes nothing outside `plugin-data/devkit/`.
7. **T-ADV-7 (Ring buffer flood / login burst):** Fire `5,000` `VarbitChanged` events in a single tick (and during `GameState.LOGGING_IN`). Assert buffer size never exceeds `2,048`, older gameplay events are not wiped by a login sync burst, and expired events (`> windowSeconds` old) are excluded when `Fail` freezes the snapshot.
8. **T-ADV-8 (Malformed multi-chunk paste atomicity):** Paste 3 JSON chunks where chunk 1 and chunk 3 are valid checklists and chunk 2 is missing `steps[1].expect`. Assert **zero** checklists are imported and the error message names `chunk 2` and `step 2`.
9. **T-ADV-9 (House-standard mechanical compliance; also asserts the dev-only flag):** Assert the `@PluginDescriptor` has `developerPlugin = true` (a regression test for the Board's dev-only rule; fail the build if it is removed). Run `HubRulesTest` (extended with `java.nio.*`, `new Gson`, `javax.sound`, `System.out`, `Filepath.Unchecked`, `Desktop`, `Robot`) + `scripts/preflight.sh --build` + `python3 tools/tokens.py --check`. Assert `0` violations and `< 50,000` calibrated tokens.
10. **T-ADV-10 (Background recording leaks what the buffer filters):** Run the T-ADV-1..3 inputs (non-local actors, human chat, RSNs, webhook config) with background recording on. Decompress every file in `recordings/` and assert `"EnemyPKer"`, `"Iron Vince"`, `"secret-token"` and every human chat line are absent from the bytes, not only from the exported report.
11. **T-ADV-11 (Retention prune and clamp):** Create 35 recordings with `maxRecordings = 30`: assert the 5 oldest are deleted and the 30 newest remain. Set the value to `5`, `0`, `-1`, `99`: assert it clamps to `10`, `10`, `10`, `30`. A recording being written is never deleted even if it is the oldest.
12. **T-ADV-12 (Size cap / flood):** Fire 5,000 `VarbitChanged` per tick for 60 simulated ticks. Assert each recording file stays `<= 8 MB` uncompressed, the writer rolls (background) or stops (manual) at the cap, the footer reports `dropped > 0`, and total disk use never exceeds `maxRecordings × 8 MB`.
13. **T-ADV-13 (Recording name / label path traversal):** Give a manual recording the label `../../evil` or `a/b\c`. Assert the file name is the sanitized `man-<timestamp>[-label]` slug (`[a-z0-9-_]`), and nothing is written outside `plugin-data/devkit/recordings/`.
14. **T-ADV-14 (Record/Stop state abuse):** Press Record twice, Stop with nothing recording, Stop twice, Record then log out then Stop. Assert at most one manual recording is open, no exception, no empty or zero-byte file left behind, and the logout closes the manual recording cleanly.
15. **T-ADV-15 (Crash mid-write):** Kill the writer after N events without closing the gzip stream. Assert the next startup lists the file, reads every complete event (truncated tail tolerated), never throws in the **Recordings** list, and prunes it like any other.
16. **T-ADV-16 (Write failure / disk full):** Make `Filepath.openOutputStream()` throw `IOException`. Assert the game thread never blocks or throws, the 10 s buffer and **Fail** snapshot still work, one sidebar notice appears (not one per event), and background recording retries on the next roll.

### 7.2 Happy-Path Functional & Headless UI Tests
1. **T-HP-1 (Multi-chunk paste formats):** Verify `ChecklistChunkParser` imports 3 checklists from (a) concatenated `{...}\n\n{...}`, (b) `[{...}, {...}]`, (c) `{"checklists": [...]}`, and (d) a Markdown document containing prose + three ```` ```json ```` blocks.
2. **T-HP-2 (`Fail` freezes at click time, not note-submit time):** Record events at `T = -8s` and `T = -1s`, click `Fail` at `T = 0s`, advance fake clock by `+25s` before typing note `"Button clipped"`, and assert the exported bundle still contains the `T = -8s` and `T = -1s` events.
3. **T-HP-3 (Screenshot chatbox mask):** Pass a synthetic `765×503` `BufferedImage` with bright marker pixels in the chatbox RSN prompt region to the screenshot masker; assert the saved PNG masks the prompt region while preserving game canvas and sidebar pixels.
4. **T-HP-4 (225 px Swing layout fit):** Render `DevKitPanel` headless via `SwingDriver` at width `225 px` in both `Checklists` and `Scenarios` tabs; assert no `JButton` text elides (`...`) and all controls remain reachable.
5. **T-HP-5 (`PluginMessage` round-trip):** Register a fake target plugin bridge on a shared `EventBus`; verify `discover` → `register` populates custom kinds in the Target's kind list, `fire-step` delivers custom fields, `dry-run` suppresses a simulated webhook and logs `dry-run-skipped`, and `probe-request` attaches `probe-response` lines to a failed checklist step.
6. **T-HP-6 (Manual Record/Stop of any length):** Record for 45 simulated seconds (longer than the 10 s window), Stop. Assert one `man-*` recording contains events from the whole span, compresses to well under the raw size (assert ratio `>= 5x` on a representative fixture), and the 10 s buffer is unaffected.
7. **T-HP-7 (Fail during recording):** Click **Fail** while a manual recording is open. Assert the Fail bundle still holds exactly the last 10 s (T-HP-2 behavior), and the open recording gains one `fail` marker with the step id and no duplicated event copy.
8. **T-HP-8 (Look back, 225 px):** Roll the background recording several times, open **Recordings** headless at `225 px`. Assert rows are newest first, show kind / length / size, no button text elides, **Copy summary** yields scrubbed Markdown, and **Delete** removes the file and the row.

---

## 8. Recommended Defaults & Checkpoints for the Board

To keep build tasks unblocked, this design adopts the following defaults (changeable in **T1**):

1. **Name, slug and home (settled 12/11 to match PR #29):** display name `Dev Kit`, `internalName = "runelite-devkit"`, `PluginMessage` namespace / `@ConfigGroup` / data dir `devkit`, living in the `devkit/` module of `runelite-plugin-dev`. No separate repo. No Hub naming rule applies (dev-only). If the Board would rather have a standalone plugin repo under `runelite_plugins/`, say so and T1 moves the module; nothing else in this design changes.
2. **Rollout Sequence (revised 12/10, Board rule: DEV-ONLY, no Hub submission at any point):** Ship **T1–T3** locally via `scripts/dev-loader.sh` + the Windows share, then dogfood across our 7 owned plugins (**T4–T6**). Board confirmed 12/10 (card 1904) to push this design PR and build T1–T6 locally; the previous "...and only then submit to the Hub" step is **withdrawn**. There is no `runelite/plugin-hub` PR for the Dev Kit.
3. **Stability of the contract (no longer a Hub freeze):** `maxRecordings` (10–30, default 30), `backgroundRecording` (default `true`), `windowSeconds` (3–30, default 10), the `devkit` `PluginMessage` namespace and the `devkit.*/v1` schema ids are still versioned, because the `DevKitBridge` copies inside Hub-bound target plugins talk to the host by message name and cannot be updated in lockstep. Change them only with a `v2` and a host that accepts both. Recording file names and the NDJSON event shape are user-visible on export, so treat `devkit.recording/v1` as a versioned schema from the first build.
4. **Agent additions the Board has not explicitly approved** (each easy to drop in T3): the `backgroundRecording` off switch; the 15 min background segment length and 8 MB per-recording cap (the Board gave only "small" and "10–30 recordings"); gzip NDJSON over SQLite.

---

## 9. Spec Interview (Q/A record)

| # | Question | Answer |
| --- | --- | --- |
| 1 | What should it do? (Board 2026-11-19) | Checklist from pasted JSON (multiple chunks → multiple checklists), record the last ~10 s when a check fails, log actions; Scenarios as the other mode; shareable on RuneLite. *(The "shareable on RuneLite" part was superseded 12/10: dev-only, see row 8.)* |
| 2 | Build now or design first? (agent recommendation, Board OK) | Design doc first (this task), then build tasks from it. |
| 3 | How do we unblock the PR push and sequence the rollout? (card 1904, Board 2026-12-10) | **Push the PR and build T1–T6 locally before any Hub submit.** Dogfood across our 7 plugins via `dev-loader.sh` before freezing config keys and the `PluginMessage` schema on the Hub. *(12/10 later: the Hub step is withdrawn, see row 8; the build-locally part stands.)* |
| 4 | What does the Record/Stop recorder amendment say? (card 3436, Board 2026-12-10) | **Manual Record/Stop buttons (capture any length; the 10 s buffer still dumps on Fail), AND always record everything in the background. Keep it small: compressed (zip, or rows in a small SQLite file), never big raw files. Keep only the last N recordings, a setting from 10 to 30 (default 30), oldest pruned automatically, so I can look back at something I did without redoing it.** → §4.5. |
| 5 | Zip or SQLite for recordings? (agent resolution of Q4's "or") | One gzip'd NDJSON file per recording: no JDBC dependency, appendable, prune = delete a file. SQLite revisited only if querying recordings becomes a need. |
| 6 | Does "last N recordings" count manual and background together? (agent assumption, unconfirmed) | Yes, one shared limit, oldest first, never the one being written. |
| 7 | What is one background "recording"? (agent assumption, unconfirmed) | A segment: rolls at login / world hop / logout or every 15 min. At 30 × 15 min the look-back is about 7.5 h of play. |
| 8 | Should the Dev Kit be Hub-installable? (Board review rule, 2026-12-10) | **No. DEV-ONLY: `developerPlugin = true`, never on the Plugin Hub.** Supersedes the 11/19 "shareable on RuneLite" idea and the earlier "omit `developerPlugin`" design. Edits: §0 summary, header, §1.3, §2.1, §4.5.2, §4.5.4, §5 preamble/§5.2/§5.3/§5.4, T-ADV-9, §8. Hub rules stay as a voluntary house standard; the target plugins' `DevKitBridge` must stay Hub-clean (they do ship). |
| 9 | Which `PluginMessage` namespace? (Board review, 2026-12-10) | `devkit` (what PR #29 uses), replacing `plugin-dev-kit`. Schema ids are now `devkit.checklist/v1`, `devkit.results/v1`, `devkit.recording/v1`. The host may also accept the old `plugin-dev-kit` namespace during transition, as PR #29's `isDevKitNamespace` does. Config group and data dir are also `devkit` (board review 12/11, "match #29"). |
| 10 | Where does the Dev Kit live? (Board review, 2026-12-11) | **In the `devkit/` module of `runelite-plugin-dev`, as PR #29 builds it** (`internalName = "runelite-devkit"`, package `com.vinnyvangogh.devkit`), not a separate `plugin-dev-kit-plugin` repo. Doc updated to match. Revisit only if the Board asks for a standalone repo (§8.1). |

---

## 10. Status and Follow-On Tasks

This task (`RUNELITE-483`) is design only: no plugin code. Per the task thread (12/10) the build is tracked under Dev Kit parent `RUNELITE-757`: this design = **3a (`RUNELITE-758`, host + panel)** + **3b (`RUNELITE-759`, constant recording)**. Section 4.5 is the spec for 3b. Open items for the Board: the unapproved additions in §8.4. PR #29 (the 3a host) is still open with its test status unverified when this doc was last updated; T1 depends on it merging.
