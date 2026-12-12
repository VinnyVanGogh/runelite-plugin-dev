# Advisory Review: Open RuneLite PRs (2026-12-10)

- **Task:** `RUNELITE-793` (`task-adf6b68c`)
- **Reviewer:** Gemini 4 Neon (advisory review only — no code changes, no merges; Claude verifies before merging)
- **Date:** 2026-12-10 (PST) / 2026-12-11 (UTC); revised 2026-12-11 PST per Board spot-check (corrected CV #80 mergeable state to `MERGEABLE`/`CLEAN` and noted `rpd #27` line refs are against reviewed head `cab699f`)
- **Scope & Verification Limits:** Read-only review of live GitHub PR metadata/diffs (`gh_read`, `pr_list`), sibling repo trees at PR head and `origin/main` (`git_read_repo`), and originating StayPoint tasks (`staypoint_task_get`). Local `./gradlew test` could not be executed in this run (shell execution was denied by the pre-tool hook in this worktree); test results cited for `bank-views-plugin#22` come from direct static inspection of the failing test line plus recorded runs on `task-acc00355`.

---

## Summary Verdicts

| PR | Repo & Branch | Head SHA | Draft | Mergeable State | Overlay Hard Rule | Verdict | Key Reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **#27** | `VinnyVanGogh/runelite-plugin-dev` (`staypoint/task-f689bd97`) | `cab699f9d93d` | No | `CLEAN` (`mergeable: true`) | PASS (docs-only) | **SEND BACK** | At reviewed head `cab699f`: missed `plugin-dev-kit` → `devkit` namespace rename at `docs/plugin-dev-kit.md:265`, stale Hub/non-dev-mode statements (`:55, :203, :317, :320, :340, :362`), broken §7.2 numbering (`:452-460`), stale PR body, and unresolved repo/slug split vs PR #29. |
| **#22** | `VinnyVanGogh/runelite-plugin-dev` (`staypoint/task-631c6ef3`) | `efec592d56e5` | Yes | `DRAFT` (`mergeable: true`) | PASS (no Java) | **CLOSE** | Incomplete 2026-12-01 draft: 47/49 round-2 PNGs were never exported, `RUNELITE-628` is in `error`, `RUNELITE-609..617` are already `done`, and commit `01aa3657` adds 26 undocumented round-1 PNGs (~20.6 MB binary bloat) to git history. |
| **#22** | `VinnyVanGogh/bank-views-plugin` (`staypoint/task-d71490ad`) | `9cce93e4fbf1` | No | Clean vs `origin/main` (`650eca62db5f`), **CI RED** | PASS (Swing panel only) | **SEND BACK** | `BankViewsPanelTest.java:168-169` calls `SwingUtilities.convertPoint(c.getParent(), ...)` before the `c.getParent() == null` guard, crashing on iteration 0 (`panel`) — CI fails (1/284) and the 225 px overflow check has never actually executed. Plus `ViewPreview.Row.label()` edge cases (`:38-45`). |
| **#80** | `VinnyVanGogh/combat-vitals-plugin` (`staypoint/task-7f3a6b4f`) | `7cf75a579461` | Yes | `DRAFT` (`MERGEABLE` / `CLEAN`; stale Nov 26 branch) | PASS (no overlay code) | **CLOSE** | Stale Nov 26 draft (git-mergeable, but heavily diverged from `main`); `RunecraftPouches` duplicates & contradicts `EssencePouch` already on `main`; `RunecraftLaps` has a 2× rate-inflation bug after breaks/untimed laps; `ChargeReminder` was written without reading `pneck-reminder`; all 3 classes are dead/unwired near the 190k/200k token cap. |

---

## 1. `VinnyVanGogh/runelite-plugin-dev#27` — Plugin Dev Kit Design Docs (`RUNELITE-483`)

- **URL:** `https://github.com/VinnyVanGogh/runelite-plugin-dev/pull/27`
- **Branch:** `staypoint/task-f689bd97` → `main` (`base: 74ea1ae194f4`, `reviewed head: cab699f9d93d`, 4 commits, 1 file changed: `docs/plugin-dev-kit.md`, `+502/-0`)
- **Note on line refs:** All `docs/plugin-dev-kit.md` line references in this section are against reviewed head **`cab699f`** (`cab699f9d93d`). PR #27 has since been updated on GitHub (to `20805ecee613`).
- **Originating task:** `RUNELITE-483` (`task-f689bd97`)
- **Mergeable state:** `mergeable: true`, `rebaseable: true`, `mergeable_state: "clean"`. CI checks: `Sourcery review` skipped, no failing checks.

### Does it do what its PR / task says?
**Mostly yes, with missed amendment edits and an outdated PR body.**
- Covers all five sections requested in `RUNELITE-483` (standalone shape + `PrivateBus`/`PluginMessage` wiring, `devkit.checklist/v1` schema + multi-chunk clipboard paste + JSON/Markdown export, 10 s local-player ring buffer + privacy scrubber + `DrawManager` masked screenshot, `runelite-compliance` Phase 0 table, and 7-plugin migration + T1–T6 build tasks + adversarial/happy-path test plan).
- Applies the 2026-12-10 Board amendment for manual Record/Stop and always-on compressed background recordings (§4.5, `maxRecordings` 10–30 default 30, tests `T-ADV-10..16` and `T-HP-6..8`, §9 Spec interview).
- Applies most of the 2026-12-10 Board review rule (`developerPlugin = true`, dev-only, never on Hub; `PluginMessage` namespace aligned to `devkit`), **but missed one namespace reference and left several pre-amendment Hub/non-dev-mode statements behind**.
- **Stale PR description:** GitHub PR body still says *"The Board's Record/Stop recorder amendment is not yet applied"* and *"before any Plugin Hub submission, so the config group and PluginMessage kinds are not frozen early"* — both contradicted by commits `7fb0846` and `cab699f`.
- **Scope drift vs `RUNELITE-757` / PR #29:** Task comment #43584 notes this design was re-homed under Dev Kit parent `RUNELITE-757` (`3a` = `RUNELITE-758`, `3b` = `RUNELITE-759`). Open PR #29 (`RUNELITE-758`) already implements the Dev Kit host directly inside `runelite-plugin-dev/devkit/` with `internalName = "runelite-devkit"` and display name `"Dev Kit"`, while `docs/plugin-dev-kit.md` still designs a separate repo (`~/Documents/dev/runelite_plugins/10-plugins-owned/plugin-dev-kit-plugin`) with `internalName = "plugin-dev-kit"` and `@ConfigGroup("plugin-dev-kit")`, deferring reconciliation to T1.
- **Unapproved agent additions (§8.4, `:478`):** Four additions still await explicit Board sign-off: `backgroundRecording` off switch, 15 min background segment roll, 8 MB uncompressed cap per recording, and gzip NDJSON over SQLite.

### Bugs & Findings (`file:line` against head `cab699f`)
1. **[Medium — Missed Board review fix] `docs/plugin-dev-kit.md:265`:** The Captured Event Streams table row **Plugin & overlay logs** still reads `PluginMessage (plugin-dev-kit / log, dry-run-skipped, probe-response)` instead of `devkit`. Every other section (§0, §1.2, §2.3, §4.3, §7.1) was updated to `devkit`.
2. **[Medium — Stale Hub/non-dev-mode leftovers]:**
   - `docs/plugin-dev-kit.md:55` (§1.3): *"Used to gate synthetic EventBus injection in standard clients."* — stale; with `developerPlugin = true`, the plugin never loads in standard clients.
   - `docs/plugin-dev-kit.md:203` (§3.1 `steps[].scenario`): *"In `--developer-mode`, shows a small `Seed` button..."* — misleading leftover from when Checklists ran without `--developer-mode`.
   - `docs/plugin-dev-kit.md:317, 320` (§4.5.2): rejects SQLite for needing *"a JDBC driver on the Hub classpath"* and flags `GZIPOutputStream` as needing verification to be *"accepted by the Hub bot"* — both stale after the dev-only rule.
   - `docs/plugin-dev-kit.md:340` (§4.5.4) and `docs/plugin-dev-kit.md:362` (§5.1 row 2): still condition live-event visibility on *"or in `developerMode`"* / *"unless `developerMode == true`"*, which is always true when `developerPlugin = true`.
3. **[Low — Broken list numbering] `docs/plugin-dev-kit.md:452-460`:** §7.1 ends at item `16. T-ADV-16`, while §7.2 starts at `10. T-HP-1` through `17. T-HP-8` (renumbering missed when items 10–16 were added to §7.1).
4. **[Low — Unverified API assumption] `docs/plugin-dev-kit.md:278`:** §4.3 step 4 assumes `Filepath` provides `createTempFile` + `moveTo` for atomic writes, but §1.3 (`:57`) only flags `Filepath.Chooser` as unverified against `client-1.13.6.jar`.
5. **[Low — Stale PR body & repo/slug mismatch] `docs/plugin-dev-kit.md:12-13, 72, 78, 418, 428, 475`:** Update the PR body to reflect commits `7fb0846` and `cab699f`, and decide whether the canonical host home is `runelite-plugin-dev/devkit/` (matching PR #29) or a separate repo before T3 / 3b starts.

### Plugin Hub Compliance Risks
- **Host plugin:** N/A for Hub review (docs-only PR; host is now `developerPlugin = true` and explicitly withdrawn from Hub submission).
- **Target plugins' `DevKitBridge` (`docs/plugin-dev-kit.md:156-157`):** Ships inside Hub-bound plugins, so Hub rules apply. Design is sound: uses `PluginMessage` only (no reflection, R06), gates `fire-step`/`dry-run` on `@Inject @Named("developerMode") boolean developerMode` so third-party plugins cannot spoof drops/webhooks in standard clients, and carries zero network/secrets.
- **Jagex Third-Party Client Guidelines (still apply dev-only):** Design enforces local-player-only actor gates (`actor == client.getLocalPlayer()`), drops all human chat, scrubs local/other RSNs, and records explicit cuts against NPC/boss mechanics (R22) and input replay (R13/R24). As noted in `:340` and `:362`, always-on background recording (§4.5) should still get a formal `runelite-compliance` Phase 0 sign-off before 3b / T3 code is written.

### Board Hard Rule (Overlays)
- **PASS / N/A.** Docs-only PR; adds no overlay code (`docs/plugin-dev-kit.md:250` states `Overlay.render() is not used`).

### Verdict: **`SEND BACK`**
Quick doc-cleanup pass: fix the missed `plugin-dev-kit` namespace at `:265`, scrub the stale Hub/non-dev-mode sentences (`:55, :203, :317, :320, :340, :362`), fix §7.2 numbering (`:452-460`), refresh the stale PR body, and align or explicitly settle the `devkit/` vs `plugin-dev-kit-plugin` home with PR #29 + Board sign-off on §8.4 additions.

---

## 2. `VinnyVanGogh/runelite-plugin-dev#22` — Plugin Icons Round 2 Manifest (`RUNELITE-628`)

- **URL:** `https://github.com/VinnyVanGogh/runelite-plugin-dev/pull/22`
- **Branch:** `staypoint/task-631c6ef3` → `main` (`base: 4b1a5ec9c903`, `head: efec592d56e5`, 2 commits, **27 files changed**, `+84/-0` + 26 binary PNGs, **DRAFT**)
- **Originating task:** `RUNELITE-628` (`task-631c6ef3`, currently in `error` stage)
- **Mergeable state:** `mergeable: true`, `rebaseable: true`, `mergeable_state: "draft"`. Neither `docs/icons-round1/` nor `docs/icons-round2.md` exists on `origin/main` (`fdad6a0cab5e`). CI checks: `Sourcery review` skipped.

### Does it do what its PR / task says?
**No — incomplete, blocked since 2026-12-01, and bundles unrequested binary bloat.**
- `RUNELITE-628` asked for 49 original 512×512 transparent PNGs exported to `~/Documents/dev/plugin-icons-src/round2/<plugin-slug>/<n>.png`, and explicitly noted *"No repo changes and no PR are needed. If a work product is required, commit `docs/icons-round2.md` listing the files."*
- Per `task-631c6ef3` comments (2026-12-01 through 2026-12-07), export was blocked because the approval gate treated `.staypoint/generated` as sensitive; only 2 of 49 PNGs (`build-guard/1.png`, `2.png`) were ever exported, 47 are missing, and none of the 16×16 / 48×48 readability, alpha, or duplicate-hash checks were completed.
- Commit `01aa3657` (`docs: round-1 icon references for the round-2 icon pass`) added **26 round-1 PNGs (~20.6 MB)** under `docs/icons-round1/` that are never mentioned in the PR title, PR body, or `docs/icons-round2.md`.
- Note also that `RUNELITE-609` through `RUNELITE-617` (*"sidebar button uses the new icon"* for all 9 plugins) are already marked `done` in StayPoint — the Board may no longer need round 2 at all.

### Bugs & Findings (`file:line`)
1. **[High — Unrequested binary bloat] `docs/icons-round1/*.png` (26 files, ~20.6 MB, commit `01aa3657`):** Adds 20.6 MB of undocumented round-1 reference PNGs directly into git history. Must not be merged.
2. **[High — Unfinished deliverable] `docs/icons-round2.md:5, 7, 25-76, 80`:** Lists *planned* destinations and transient `.staypoint/generated` UUID filenames (`01a23276-...png`) at 1254×1254 rather than exported, verified 512×512 PNGs; `Export status: pending Board action` (`:5`).
3. **[Low — Stray agent metadata] `docs/icons-round2.md:84`:** Commits the agent status trailer `Template lessons: none (nothing reusable, no review or compliance finding)` as part of the doc file.

### Plugin Hub Compliance Risks
- **None in this PR** (no Java/plugin code). Any final icons later copied into plugin repos must remain original pixel art without copied Jagex sprites or the Discord logo.

### Board Hard Rule (Overlays)
- **PASS / N/A.** No Java or overlay code.

### Verdict: **`CLOSE`**
Stale, incomplete draft (untouched since 2026-12-01) carrying 20.6 MB of undocumented round-1 binaries and an unexported manifest, while `RUNELITE-628` is in `error` and `RUNELITE-609..617` are already `done`. The UUID mapping is already preserved in task doc `icons-round2` on `task-631c6ef3` if the Board ever wants to finish exporting from StayPoint's generated directory — close PR #22 unmerged so the 20.6 MB PNGs never enter `main`.

---

## 3. `VinnyVanGogh/bank-views-plugin#22` — Live-Client Panel Bug Fixes (#21–#23) (`RUNELITE-660`)

- **URL:** `https://github.com/VinnyVanGogh/bank-views-plugin/pull/22`
- **Branch:** `staypoint/task-d71490ad` → `main` (`head: 9cce93e4fbf1`, 1 commit, 4 files changed: `BankViewsPanel.java`, `ViewPreview.java`, `BankViewsPanelTest.java`, `ViewPreviewTest.java`, `+190/-12`, non-draft)
- **Originating task:** `RUNELITE-660` (`task-d71490ad`)
- **Mergeable state:** **Clean git merge** against `origin/main` (`650eca62db5f`, verified via `git_read_repo`: none of the 4 touched files changed on `origin/main`), **but CI IS RED** (both GitHub `build` runs 46796630032 and 46796584946 failed with exit code 1; 1/284 test failures recorded on `task-acc00355`, directly confirmed below).

### Does it do what its PR / task says?
**Production changes address #21–#23, but the mandatory 225 px regression test is broken and has never actually verified #21.**
- **#21 (Setups description & "How it works" text clipping):** Replaces fixed-width HTML `<div style='width:150px'>` with a dynamic `WrapLabel` (`BankViewsPanel.java:74-130`) that measures `BasicHTML` `View` at the component's actual width. Likely fixes wrapping in `BoxLayout(Y_AXIS)`, **but is unverified** because `nothingIsWiderThanThePanelAt225px()` crashes on iteration 0 before checking any component.
- **#22 (Consistent "Add to Bank Tags" & "Copy for Bank Tags import" buttons):** Fixed (`BankViewsPanel.java:945-994`). Non-layout views (`VALUE_TIERS`, `ALCH_TIERS`, `JEWELLERY`, etc.) now always show both `"Add to Bank Tags"` and `"Copy for Bank Tags import"` (`tagWrap` stays visible and is omitted from `cardTagWraps`), and `exportControls` (`FOOD`, `SKILL_SETUPS`, `USER_SETUPS`, `BIS`) adds `createCopyImportButton(mode)`. Setup-style views additionally show `"Add groups as Bank Tags"` when selected.
- **#23 (Repeated counts in preview rows like `Top 8 · 8 items · 3.17M (8)`):** Mostly fixed (`ViewPreview.java:38-45`, `BankViewsPanel.java:194`). `ViewPreview.Row.label()` omits ` (N)` when `header` matches `.*\b<N> items?\b.*`, though edge cases remain (below).
- **Missing task requirement:** `task-d71490ad` required pasting passing `./gradlew test` totals and a Ship Review card; the run errored before fixing CI or creating the card.

### Bugs & Findings (`file:line`)
1. **[Blocker — CI RED] `src/test/java/com/vinnyvangogh/bankviews/BankViewsPanelTest.java:168-172`:**
   `nothingIsWiderThanThePanelAt225px()` runs:
   ```java
   java.awt.Point p = SwingUtilities.convertPoint(c.getParent(), c.getLocation(), panel);
   if (c.getParent() == null || c.getWidth() == 0)
   {
       continue;
   }
   ```
   `collect(panel, all)` adds the root `panel` at index 0 (`panel.getParent() == null`), and line 168 calls `convertPoint(null, ..., panel)` **before** the null-parent skip on line 169. Because `panel` is not in a displayable `Window`, `convertPoint(null, ...)` immediately throws `"Source component not connected to component tree hierarchy"`.
   - **Impact:** Breaks CI (`1/284` failing) and means **zero** components have ever been checked against `<= 225`. Fixing the guard order may uncover real 225 px overflow (e.g., long buttons `"Copy for Bank Tags import"` / `"Add all views to Bank Tags"` or `statusText` `"Not applied: bank shows normally"` inside 169 px / ~154 px inner card width).
2. **[Medium — Test blind spots] `src/test/java/com/vinnyvangogh/bankviews/BankViewsPanelTest.java:150-177, 180-208`:**
   - Line 164 checks `if (!c.isShowing() && !c.isVisible())`: in an unshown headless tree, `isShowing()` is always `false`, while children inside hidden containers (`managePanel`, hidden `prayerModeContainer`, unselected `cardTagWraps`) still report `isVisible() == true`. Walk ancestors up to `panel` to check effective visibility.
   - `nothingIsWiderThanThePanelAt225px()` never calls `panel.setPreview(...)`, never selects `BankViewMode.SETUPS`, and never switches `CombatSetupType.MELEE_PRAYER`, leaving preview rows and Setups prayer controls unchecked at 225 px.
   - `everyViewCardHasAnAddToBankTagsButton()` (`:180-208`) counts buttons without asserting they are actually visible.
3. **[Medium — Edge cases] `src/main/java/com/vinnyvangogh/bankviews/ViewPreview.java:38-45`:**
   - `header.matches(".*\\b" + itemCount + " items?\\b.*")` throws `NullPointerException` if `Row` is constructed directly with `header == null` (safe only via `ViewPreview.of()`, which calls `plainText()`).
   - Case-sensitive (`"8 Items"` still appends `(8)`) and does not detect headers that already contain `" (" + itemCount + ")"` — notably, `ViewPreviewTest.java:80` itself tests a header `"Tier 1 (3)"`, for which `Row.label()` returns `"Tier 1 (3) (3)"`.
   - Recompiles the regex on every call (minor).
4. **[Low — Fragile layout contract & style] `src/main/java/com/vinnyvangogh/bankviews/BankViewsPanel.java:110-129`:**
   - `WrapLabel.getPreferredSize()` returns preferred width `0` (`new Dimension(0, height)`) and mutates `lastWidth = outer` as a side effect. Works inside vertical `BoxLayout` + `ViewportWidthPanel`, but would collapse to 0 px width if reused in `FlowLayout` or `BorderLayout.WEST/EAST`.
   - Inline fully qualified class names (`java.awt.event.ComponentAdapter`, `javax.swing.text.View`, `javax.swing.plaf.basic.BasicHTML`, and `java.awt.*`/`javax.swing.*` in `BankViewsPanelTest.java:125-200`) instead of imports.
   - `CHANGELOG.md` has no entry for these fixes.

### Plugin Hub Compliance Risks
- **None.** Pure Swing sidebar panel and pure-Java `ViewPreview` model; zero network, file I/O, reflection, menu/widget mutations, or game-state leaks.

### Board Hard Rule (Overlays)
- **PASS / N/A.** Touches zero overlay files (Swing `PluginPanel` only).

### Verdict: **`SEND BACK`**
Fix `BankViewsPanelTest.java:168-172` (check `c.getParent() == null || c.getWidth() == 0` and ancestor visibility before `convertPoint`), expand the 225 px test to cover a populated preview and `SETUPS` mode, fix any real 225 px overflow that surfaces, harden `ViewPreview.Row.label()` for null/case/`(N)` headers, replace inline FQNs with imports, confirm green `./gradlew test` + CI, and create the Ship Review card (plus Board live-client visual check before merge).

---

## 4. `VinnyVanGogh/combat-vitals-plugin#80` — Runecrafting Suite Part 1 (`RUNELITE-467`, Draft)

- **URL:** `https://github.com/VinnyVanGogh/combat-vitals-plugin/pull/80`
- **Branch:** `staypoint/task-7f3a6b4f` → `main` (`head: 7cf75a579461`, open **DRAFT** since `2026-11-26`)
- **Originating task:** `RUNELITE-467` (`task-7f3a6b4f`)
- **Mergeable state:** **`MERGEABLE` / `CLEAN` (draft)** per GitHub (`gh` re-verified 2026-12-11; originally flagged as conflicting by visual inspection of `BRIEF.md`, now confirmed clean).
  - Re-verified via `git_read_repo` against `origin/main` (`7c2beb6c0762`): `origin/main` inserted `### Replace-more bundle, compliance verdicts (RUNELITE-363)` at `BRIEF.md:912-942` *before* the `---` divider preceding `## Reporting`, whereas PR #80 inserted `## Runecrafting suite and Kourend Library: compliance verdicts (RUNELITE-467)` at `BRIEF.md:890-924` *after* that `---` divider, so git merges `BRIEF.md` cleanly.
  - `origin/main` has still diverged heavily since 2026-11-26 (174 classes in `src/main` vs 149 on PR #80's branch; PR #95 refactored 101 files and moved tables to TSV resources to hold `main` at **188,013 tokens** against the 190k/200k Hub cap).
  - The daemon Ship Review suite on `task-7f3a6b4f` timed out after 3 hours waiting on the suite lock and never completed.

### Does it do what its PR / task says?
**No — only a tiny, unwired, and partly flawed sliver of `RUNELITE-467`.**
- `RUNELITE-467` requested Runecraft parity, Kourend Library parity, GOTR, lap tracker, ZMI helper, dense essence, pneck reminder, pouch usage, and an Immersive Skilling focus mode, all wired into CV's skilling badge/sidebar with alerts, voice, compliance checks, and a source-feature map.
- PR #80 adds only:
  1. An unverified compliance table in `BRIEF.md:890-924` (explicitly admits none of the Hub pages or licences were fetched).
  2. Three small, **completely unwired** pure-Java classes (`RunecraftLaps`, `RunecraftPouches`, `ChargeReminder`) plus 3 unit test files. Zero wiring into `CombatVitalsPlugin`, `CombatVitalsConfig`, overlays, or sidebar; nothing works in-game.

### Bugs & Findings (`file:line`)
1. **[High — Rate-inflation math bug] `src/main/java/com/vinnyvangogh/combatvitals/RunecraftLaps.java:45-62, 109-123` (hidden by weak test `RunecraftLapsTest.java:50-59`):**
   `crafted()` unconditionally adds `runesMade` and `xpGained` to `runes` and `xp` (`:46-47`) even when the lap is **untimed** (`lapStart == null` on first craft without `start()`, or `lap > IDLE_GAP` after a >5 min break), while `active` only accumulates timed laps (`:55`). `runesPerHour()` and `xpPerHour()` (`:109-123`) then divide *all* `runes`/`xp` by *timed-only* `active`:
   - In `RunecraftLapsTest.breakIsNotCountedAsLapTime()` (`RunecraftLapsTest.java:50-59`): 100 runes in 60 s, then a 30-min break, then 100 runes untimed → `runes = 200`, `active = 60 s` → `runesPerHour()` returns **12,000/hr** instead of **6,000/hr** (2× inflated!). The test only checked `assertTrue(l.runesPerHour() > 0)` (`:58`), masking the bug.
   - Same 2× inflation happens whenever `crafted()` is called without an initial `start()` call followed by one timed lap.
2. **[Medium — Zero-duration lap edge case] `src/main/java/com/vinnyvangogh/combatvitals/RunecraftLaps.java:51-59`:**
   If two `crafted()` calls share the same `Instant` (`lap.isZero()`), `!lap.isNegative()` is `true`: `timed++` increments, `best` becomes `Duration.ZERO`, and on the next lap `best.isZero()` is still `true` so `best` is overwritten inconsistently.
3. **[High — Duplicates & contradicts `EssencePouch.java` already on `main`] `src/main/java/com/vinnyvangogh/combatvitals/RunecraftPouches.java:7-9, 15-32, 40-56, 105-114`:**
   - `EssencePouch.java` **already exists on `main`** (and even on PR #80's own branch, acknowledged in `BRIEF.md:904`!) and uses RuneLite's authoritative server varbits/varps (`VarbitID.*_ESSENCE_POUCH`, `VarPlayerID.RCU_POUCH_DEGRADATION_*`, `VarbitID.RCU_POUCH_DEGRADATION_COLOSSAL`) plus Runecraft-level Colossal capacity scaling (`8/16/27/40`).
   - `RunecraftPouches.java` ignores `EssencePouch` and hardcodes wrong/unverified assumptions:
     - `COLOSSAL(40, 0)` (`:21`) hardcodes capacity 40 and `usesBeforeDegrade = 0` ("unknown or does not degrade") — both wrong in OSRS (Colossal scales 8/16/27/40 by RC level and degrades via `VarbitID.RCU_POUCH_DEGRADATION_COLOSSAL`).
     - `fill()` (`:53`) increments `uses++` once per call even for a 1-essence partial fill and never steps capacity down as the pouch degrades.
     - Javadoc (`:7-8`) falsely states *"Capacities and use limits are plain numbers passed in by the caller so they can be corrected without touching this class"* — the constructor (`:40-43`) only accepts `enum Kind` with hardcoded literals.
4. **[Medium — Misunderstood & unverified source feature] `src/main/java/com/vinnyvangogh/combatvitals/ChargeReminder.java:7-9` & `BRIEF.md:916`:**
   Javadoc admits the Hub `pneck-reminder` page was never read. In OSRS, "pneck" is a **Phoenix necklace** (single-use trigger item, not a multi-charge item like a 16-charge Binding necklace). `ChargeReminder` is a 66-line generic integer threshold wrapper with no item IDs, no game-event hooks, and no verification of the target Hub plugin's actual behavior.
5. **[High — Dead code near Hub 200k token cap]:**
   None of the 3 classes are referenced from `CombatVitalsPlugin` or any other class in `src/main`. With `origin/main` at ~188,013 tokens (against the 190k internal / 200k Hub bot limit), merging unwired/duplicate classes wastes scarce token budget.

### Plugin Hub Compliance Risks
- **Code in PR #80:** Pure Java with no RuneLite client calls, reflection, network, menu, or widget writes — mechanically safe.
- **Compliance doc (`BRIEF.md:890-924`):** Useful starting triage (correctly cuts `gotr-autopilot` automation, rejects `easy-empty` menu reordering, and warns against `Immersive Skilling` unhiding components or altering click zones), **but incomplete**:
  - Leaves all Hub plugin pages and **licences** UNVERIFIED (`:893-894`) — must verify BSD-2 compatibility or clean-room reimplement before coding.
  - Correctly flags two features that need a full `runelite-compliance` Phase 0 precedent check before implementation: GOTR `"which guardians to use next"` (`:907`) and ZMI `"optimal path"` (`:915`, high risk of crossing into automatic "where to stand" / mechanic-solver territory).

### Board Hard Rule (Overlays)
- **PASS / N/A.** Adds zero overlay code.

### Verdict: **`CLOSE`**
Stale Nov 26 draft (git-mergeable, but heavily diverged from current `main`) whose 3 classes are unwired, partly buggy (`RunecraftLaps` 2× rate bug), partly wrong/redundant (`RunecraftPouches` vs `EssencePouch` on `main`), or unverified (`ChargeReminder`), while `combat-vitals-plugin` `main` sits at ~188k/200k tokens. Close PR #80 unmerged; salvage only the `BRIEF.md` compliance table into a fresh Phase 0 compliance check (fetching actual Hub pages/licences and measuring token budget) on current `main` for the follow-up tasks (`RUNELITE-559` / `RUNELITE-560`).
