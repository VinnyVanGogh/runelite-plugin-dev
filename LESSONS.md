# Plugin Hub lessons ledger

Every lesson a plugin paid for, where it came from, and where the template now
carries it. **Read this before starting plugin work. Add a row whenever a run
hits a Plugin Hub review comment, makes a compliance fix, or produces a pattern
another plugin would reuse** (rule: `CLAUDE.md`, "Every lesson goes back into
the template").

Plugin repos live in `~/Documents/dev/runelite_plugins/10-plugins-owned/`:
GIM = `group-ironman-plugin` (GIM Utilities), CV = `combat-vitals-plugin`
(Combat & Skilling Vitals), QR = `questpath-plugin` (Quest Route). Commits
are in those repos.

"Enforced" means a build or preflight failure. "Documented" means a checklist
line or skill text only, because it cannot be checked mechanically.

| # | Lesson | Source | Where the template carries it | Strength |
| --- | --- | --- | --- | --- |
| 1 | Files only through the **Filepath API**: `@PluginDescriptor(internalName)` + `getPluginDirectory()`; `legacyDataDirectory` to migrate. Never `java.io.File` / `RUNELITE_DIR`. | Reviewer on runelite/plugin-hub#20149: "New plugins are required to use the Filepath API". GIM `a4394ac` (PR #26); CV `68131b6` (PR #48, 1.2.0, *My sounds*). | Core descriptor sets `internalName`; `modules/storage`; `HubRulesTest`; `preflight.sh`; `AGENTS.md` File I/O; hub-submit checklist. | Enforced |
| 2 | Resources only via **`getResourceAsStream`**, never `getResource`, even for an existence check. | CV `68131b6` replaced `getResource(path) != null`; GIM `RegionNames.java:40`; 00-hub `PLUGIN-HUB-PLAYBOOK.md:187`. | `HubRulesTest`; `preflight.sh`; `AGENTS.md` Resources. | Enforced |
| 3 | The Hub's automatic review **skips plugins over 200k tokens** (main code only; comments, resources, tests and README do not count). Aim under 190k. | GIM bot count 204k on runelite/plugin-hub#20149; GIM `tools/tokens.py` `4432260` (PR #79); StayPoint task-1338d75c. | `template/core/tools/tokens.py` (`--check`); `preflight.sh` warns at 190k, fails over 200k. | Enforced |
| 4 | Third-party network calls (Discord webhooks, non-RuneLite servers) need the `@ConfigItem` **warning** string, opt-in, **and `warning=` in the Hub manifest**. | GIM `BRIEF.md:190-205` (Discord), QR `docs/hub-submission.md:11-13`. Proposed, not yet through review: confirm on the first submission that ships it. | `preflight.sh` (config warning string); hub-submit `references/manifest.md`. | Partly enforced |
| 5 | Talk to another plugin only through **`PluginMessage`**, never reflection. Shortest Path: namespace `shortestpath`, `path` with `{"target": Set<WorldPoint>}`, `clear` with `{}`; it asserts the client thread. | QR `ShortestPathBridge.java:476` (`4c54ee5`); GIM `ShortestPathBridge.java:246` (`cf7277f`); CV `b73e158`. | `HubRulesTest` + `preflight.sh` fail on reflection; `api-traps.md`; `BACKLOG.md` `shortest-path`. | Enforced (reflection) |
| 6 | **Headless UI tests and README screenshots**: `SwingDriver` (no Robot, no window), `./gradlew screenshots` / `readmeShots` from made-up scenes; tests run with `java.awt.headless`. HTML `JLabel`s collapse whitespace, so assert on `SwingDriver.plain(...)`. | GIM `055a2c8` (SwingDriver), `e92b68c` (ReadmeShots), `612f9b8` (PR #71, whitespace); CV `706641f`, `79d79be`. | Core `build.gradle` runs tests headless; `BACKLOG.md` `ui-testkit`; build skill. | Documented + headless default |
| 7 | **No real account names** in screenshots or committed data: made-up names (GIM fixtures: "Iron Teacups", "Ember Fox"). | GIM `GimPanelFixture.java:30`; CV `79d79be` removed 4 shots that showed an account name. (The brief's "GIM1 / Member 1" convention is not in any repo yet.) | `docs/README.md`; `SETUP.md`; hub-submit checklist. | Documented |
| 8 | **Login is a baseline, never progress**: StatChanged / varbits during the login sync seed state; re-baseline on every out-of-game state, account-hash change and `RuneScapeProfileChanged`; skip everything for accounts outside the group. | GIM `7db23f3` (PR #76, task-a1b955f8), `57965e7` (PR #75); CV `284e099` (PR #45, task-8017f6d4). | Build skill `conventions.md` "Login is a baseline"; `BACKLOG.md` `login-gate`. | Documented |
| 9 | **Discord posts group per member and kind and edit in place** (`?wait=true` for the id, PATCH `/messages/<id>`), persisted across restarts; storage posts show the **net** value. | GIM `d2c98dc` (PR #76, task-97cac232), `4355a04` (PR #78, task-efbf3bad). | `BACKLOG.md` `discord`; build skill. | Documented |
| 10 | **Voice clips**: every line the list names must be bundled (`VoiceLinesTest`), generated with Kokoro `af_heart` by `tools/voice/generate_voice.py`. | CV `1556075`, `9bd97b4`; `VoiceLinesTest.java:111-128`. | `BACKLOG.md` `voice`; build skill. | Documented |
| 11 | **README short, setup in SETUP.md**; README walkthrough text is tested against the code. | CV `79d79be` (README 661 lines -> short + SETUP.md, `DocsLinksTest`); CV `PanelLayoutTest.theReadmeHasEachTabsWalkthrough` (`706641f`). | Core `README.md` + `SETUP.md`; `preflight.sh` warns over 120 lines; hub-submit checklist. | Partly enforced |
| 12 | **Hub process**: one PR per plugin, push fixes to it; `waiting for author` label = 7-day close with no grace; an update is a one-line `commit=` change; check the slug on the Hub index first. | 00-hub `PLUGIN-HUB-PLAYBOOK.md:167,238`; hub fork `73761d0b0`; QR `docs/hub-submission.md:22`; GIM `BRIEF.md:118`. | `new-plugin.sh` refuses a taken slug; `hub-watch.py`; hub-submit skill. | Partly enforced |
| 13 | **Keep agent files out of the published repo** (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `.staypoint/`). Still tracked today in GIM (`AGENTS.md`, `.claude/PLANNING.md`), CV (`AGENTS.md`) and QR (`AGENTS.md`, `CLAUDE.md`). | GIM/CV `.gitignore` cover only `CLAUDE.md`; QR `docs/hub-submission.md:35`. | Core `.gitignore`; `preflight.sh` fails if tracked. | Enforced (new plugins) |
| 15 | **Manual testing needs realistic data, and a way to inject any state on demand**: a dev-only (src/test) "Scenarios" sidebar with built-in scenarios (bank, drops, pets, charges, looting bag), a **Paste JSON** panel (event, list or scenario, validated with step-naming errors), and named scenarios saved through the Filepath API. Documented examples are parsed by a test so they cannot rot. | Board 2026-11-16 (task-0714f81c); GIM `src/test/.../scenarios/` was the seed. | Core `src/test/java/.../scenarios/`, `src/test/resources/scenarios/`, `SCENARIOS.md`, `ScenarioHarnessTest`; the launcher loads `ScenariosPlugin`. | Documented + tested (not in the Hub jar) |
| 16 | **Dev scenarios target one plugin by default**: a private `EventBus` with only the owning plugin registered (no reflection), "All plugins" kept for cross-plugin tests; outputs stay real (webhooks really post), with an optional "Dry run" toggle default OFF; button row fits 225 px; Discord showcase scenarios (Twisted bow CoX, pet, collection log, 99, boss PB) preview posts. | Board 2026-11-18 (task-69a8cd61, commit 018e7eb). | `scenarios/PrivateBus.java`, `DryRun.java`, `ScenarioPanel.java`, `SCENARIOS.md`, `scenarios/07..11-showcase-*.json`. | Documented + tested (not in the Hub jar) |
| 17 | **Every plugin carries a "Report a bug" entry that copies a ready report and opens our Discord `#bug-reports`; the plugin sends nothing itself.** Secrets (webhooks, tokens, group keys) are redacted by key and value; the invite is one constant. | Board 2026-11-20 (RUNELITE-500, task-91a0a490). | `modules/report-bug` (`--with report-bug`), `MODULE.md`, `<Prefix>BugReportTest`. Not yet compiled in CI: see PR. | Documented + tested |
| 14 | **Gradle in the StayPoint build_test sandbox**: test JVM headless (macOS AWT aborts with exit 134 otherwise), resolve offline from the cache, a `.staypoint/test.toml` Gradle suite with a cold-cache timeout. | QR `2e20d8a`; CV `df31aa7`, QR `942c96e` (test.toml); STAYPOINT #719. No plugin has a `gradle.properties` or init script for it. | Core `build.gradle` `test { java.awt.headless }`; pinned client version. | Partly enforced |

## Not yet in the template (open)

- The existing plugins still track agent files (row 13). Fixing that is a
  change on each plugin's own branch, not here.
- `warning=` in the Hub manifest (row 4) has not been through a review yet.
  Whoever ships it first records the reviewer's response here.
