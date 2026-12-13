# runelite-plugin-dev

Everything learned building and shipping [Combat
Vitals](https://github.com/VinnyVanGogh/combat-vitals-plugin) to the RuneLite
Plugin Hub, as three Claude Code skills, a scaffold, and a watcher.

Claims in here are tagged **[measured]**, **[sourced]** or **[inferred]**.
Combat Vitals merged after 14 days with **zero human reviews**, so a lot of
what a submission *needs* is still unconfirmed — the files say so where that
is true, rather than pretending otherwise.

## The skills

| Skill | When | What |
| --- | --- | --- |
| `runelite-compliance` | before designing anything | the forbidden-features list, precedent search, a verdict per feature |
| `runelite-plugin-build` | scaffolding and writing code | the scaffold script, the modules, conventions, API traps |
| `runelite-hub-submit` | shipping and tracking | manifest, checklist, PR body, the 7-day stale bot, real timing data |

Install by symlinking each into `~/.claude/skills/`:

```sh
for s in runelite-compliance runelite-plugin-build runelite-hub-submit; do
  ln -sfn "$PWD/skills/$s" "$HOME/.claude/skills/$s"
done
```

## The scaffold

```sh
scripts/new-plugin.sh "Slayer Ledger" \
  --description "Tracks slayer task progress" \
  --tags "slayer,task,tracker" \
  --with overlay,stats
```

Writes a repo that builds, passes the pre-submission audit, and carries the
decisions that are invisible until they bite: a pinned (never `-SNAPSHOT`)
`runelite-client`, Java 11, the macOS `--add-exports` line the dev client
needs, a `.gitignore` that keeps agent files and live captures out, CI, and
the Hub scripts vendored in.

### Where plugins go

**Every plugin is created under `~/Documents/dev/runelite_plugins/`**, one
directory per plugin, each its own git repo. That is the scaffold's default
target and it is the only place to put one; the dev directory itself stays
free of repos that cannot be told apart from everything else in it.

Override with `--dir` for a one-off, or `RUNELITE_PLUGIN_ROOT` to move the
whole collection. This repo — the template, skills and scripts — stays where
it is; it is the toolchain, not a plugin.

Modules: `overlay`, `http`, `pure-logic`, `inventory`, `stats`, `storage`.
Each has a `MODULE.md`. Planned ones are in `template/modules/BACKLOG.md`.

Every scaffold also gets `HubRulesTest` (fails the build on `java.io.File`,
`RUNELITE_DIR`, `getResource(`, reflection, subprocesses), `tools/tokens.py`
(the Hub's 200k-token automatic-review limit), `SETUP.md`, and a `.gitignore`
that keeps agent files out. Why each exists, with citations: `LESSONS.md`.

`bash scripts/test-template.sh` scaffolds a throwaway plugin into `$TMPDIR`, builds
it, and proves each rule fails the build and preflight when broken.

## The scripts

Vendored into every scaffolded repo, so they work with no shared paths.

| Script | What |
| --- | --- |
| `new-plugin.sh` | scaffold from the template |
| `preflight.sh` | audit for the mechanically detectable rejections |
| `hub-watch.py` | poll the PR *and* the Hub index; notify on macOS |
| `install-watcher.sh` | launchd agent, 30-minute polling |
| `pr-dash.py` | live terminal dashboard (textual) |

`preflight.sh` was calibrated against two real repos: it reported nothing on
Combat Vitals, which passed Hub review, and flagged reflection and
widget-action writes on `questpath-plugin`, which would not. Since the
Filepath API and agent-file checks were added, it also fails any existing
plugin that still uses `java.io.File` or tracks `AGENTS.md`; that is the
point.

### Merged is not live

A merged PR still has to build on the Hub's own infrastructure. The index at
`api.runelite.net/runelite-<version>/pluginhub` is what proves it did, and it
gives install counts. `hub-watch.py` treats that transition as its own state,
which is the one worth a notification.

## The dev loader

`scripts/dev-loader.sh` starts one RuneLite developer client with any mix of
our plugins, each built from its newest `main`, so they can be tested together
(GIM Utilities and Combat Vitals while skilling, say). It lives here, not in
any plugin, and is not vendored into scaffolded repos.

```sh
scripts/dev-loader.sh                   # fzf: "All plugins" or "Choose..."
scripts/dev-loader.sh --all             # every plugin, no picker
scripts/dev-loader.sh --plugins combat-vitals,"GIM Utilities"
scripts/dev-loader.sh --fast            # skip the plugins' tests
scripts/dev-loader.sh --dry-run         # print every step, change nothing
scripts/dev-loader.sh --restore         # undo a session that died mid-way
scripts/dev-loader.sh --merge-all       # test, update, squash-merge every open PR over REST (no AI); skips drafts, .merge-hold entries, runelite/ origins; also [m] at the unmerged prompt
scripts/dev-loader.sh --keep-session    # see "RuneLite account" below
scripts/dev-loader.sh --install-only --plugins combat-vitals,questpath
                                        # refresh the jars that stay in sideloaded-plugins, no client
scripts/dev-loader.sh --no-publish-share   # don't copy the jars to the Windows share
scripts/dev-loader.sh --no-test-set        # skip the test-session plugin overrides
scripts/dev-loader.sh --debug              # pass --debug to RuneLite (off by default to avoid log flood)
scripts/dev-loader.sh --no-perf            # disable Java Flight Recorder perf monitoring
scripts/dev-loader.sh --perf-live          # also log per-plugin CPU share once a minute
scripts/dev-loader.sh --perf-summary       # summarize the newest .perf/*.jfr recording
scripts/perf-summary.sh [path/to/file.jfr] # standalone summary command
```

### RuneLite Dev.app

A double-click app for the loader, so tools that can only be granted a real
`.app` (Gemini Computer Use) can drive the dev client.

```sh
scripts/build-dev-app.sh        # builds ~/Applications/RuneLite Dev.app (sips + iconutil, no Xcode)
open "$HOME/Applications/RuneLite Dev.app"
```

It runs `scripts/dev-loader.sh --all --fast --no-prompt --dock-name "RuneLite Dev"`
from this repo's main checkout (rebuild the app if the repo moves) and writes
everything to `~/.runelite/dev-loader/app.log`. A second launch while a loader
session is live (`~/.runelite/dev-loader/pid`) raises the running client
instead of starting another. `--no-prompt` (also usable by hand) skips the
`[c]/[m]/[Enter]/[q]` menu and never reads stdin. Unsigned: no signing or
notarization. Tests: `tests/dev-app.test.sh`.

**Performance monitoring (Java Flight Recorder).** On by default: the loader
passes `scripts/perf/jfr-init.gradle` to the host plugin's `./gradlew run` so
the client JVM starts with `-XX:StartFlightRecording` (`settings=profile`,
`disk=true`, `dumponexit=true`, `maxsize=256m`) writing to `.perf/session-*.jfr`
(gitignored) with no changes to any plugin repo. On client exit — or anytime
with `scripts/dev-loader.sh --perf-summary` / `scripts/perf-summary.sh` —
`scripts/perf/JfrSummary.java` reads the recording via `jdk.jfr` and reports,
per `com.vinnyvangogh.<plugin>` package plus `other` (RuneLite, Hub plugins,
game client): CPU sample share, allocation rate, top 5 hot methods, Client
thread time estimate, GC pauses, and Swing EDT stalls over 100 ms with the
top stack frames, reusing the budgets in `template/perf/docs/PERFORMANCE.md`.
Pass `--perf-live` for a one-line per-minute live CPU share readout (JDK 14+),
or `--no-perf` to turn JFR off. If `jfr` is unavailable with the installed JDK,
the loader warns and starts the client without perf monitoring. Old recordings
are pruned automatically to keep only the newest 10 `session-*.jfr` files.

**Client logging (no terminal flood).** By default the dev client starts with
`--developer-mode` and *without* `--debug` (pass `--debug` to turn RuneLite
debug logging back on). Client stdout and stderr are redirected to
`.perf/client-<session>.log` (matching the `.jfr` session timestamp, gitignored,
and pruned to the newest 10 logs) so the terminal only shows the loader's own
lines, `Client log: <path>`, and the perf summary on exit.

**Windows share.** When `/Users/Shared/RuneLite` exists, every run (and
`--install-only`) also calls `scripts/publish-runelite-share.sh`, which copies
our plugin jars to `/Users/Shared/RuneLite/plugins` as `<slug>.jar` with a
`SHA256SUMS.txt`. A Windows PC reading that folder over SMB
(`\\<mac>\RuneLite\plugins`) through `Run-All-Plugins.cmd` gets the same jars.
No folder, no publish, no message; a failed publish only warns.

Suggested alias:

```sh
alias rldev="$HOME/Documents/dev/runelite-plugin-dev/scripts/dev-loader.sh"
```

**Picking.** Plugins are the directories with a `build.gradle` under
`~/Documents/dev/runelite_plugins/10-plugins-owned`, listed by the
`displayName` in `runelite-plugin.properties`. In "Choose...", SPACE marks,
typing filters, Enter confirms. `--plugins` matches directory, slug
(`rootProject.name`) or display name, case-insensitively.

**Newest main, without touching your work.** Each plugin is fetched. A
checkout on `main` with no uncommitted changes to tracked files is
fast-forwarded. A checkout on another branch, or with changes, is left
exactly as it is: `origin/main` is built from a temporary worktree instead,
and the loader says so. Untracked files (`.worktrees/`, notes) do not count as
changes. A repo with a clean, detached `.worktrees/final-main` (GIM keeps
one) has that worktree moved to `origin/main` and built there instead, so the
client you start by hand from it later is the same code.

**Unmerged work is a warning, never a build.** Open PRs (`gh pr list`) and
local or `origin` branches not merged into main are listed, then
`[c] Copy for AI / [Enter] continue / [q] quit`. Copy for AI puts Markdown on
the clipboard with, per PR or branch: number, title, branch, head sha,
ahead/behind main, mergeable state, checks, created and updated dates, the
StayPoint task (from `staypoint/task-<id>` branch names, via
`staypoint task show`), last commit subject and the PR URL. It ends with
"Give me status and what each one does, and plan what to do with them."
Branches whose head is a merged PR's head are hidden, so squash merges do
not show up as unmerged.

**One client, every plugin once.** GIM Utilities, when picked, starts the
client through its own `./gradlew run` (newest RuneLite, `--developer-mode`);
without it the first picked plugin does (`DEV_LOADER_LAUNCHER=<slug>` picks
another). The rest are built with `./gradlew jar` and copied to
`~/.runelite/sideloaded-plugins/dev-loader--<slug>.jar`. The launching plugin
is never also sideloaded. The loader records what it copies in
`~/.runelite/dev-loader/sideloaded.manifest` and only ever removes files named
there.

**Earlier jars are backed up, not deleted.** A jar already in
`sideloaded-plugins` whose name contains a picked plugin's slug (say a
`combat-vitals.jar` you copied by hand) would load twice, so it is moved to
`~/.runelite/dev-loader/backups/<time>/sideloaded-plugins/` for the session
and moved back when the client exits (or by `--restore` after a crash). Jars
that match no picked plugin stay and load too, with a warning.

**`--install-only`** skips the client: it builds each picked plugin except GIM
(which you run from its own checkout) and copies it to
`sideloaded-plugins/<slug>.jar` for good, moving the jar it replaces to the
backups folder. It does not touch profiles, so it runs while a client is open;
the new jars load at the next dev client start. GIM is synced (its
`final-main` moved) but not built, since a running client may be using it.

**Plugin Hub copies are switched off, then put back.** The loader refuses to
run while any RuneLite client is open. Before launch it takes each picked
plugin's slug out of `runelite.externalPlugins` in every profile under
`~/.runelite/profiles2/` (not RuneLite's internal `$rsprofile`), recording
the old value and a full copy of the file under `~/.runelite/dev-loader/`
first. When the client exits, normally or by Ctrl-C, it puts the exact old
value back. If the list changed during the session (you installed something
in the dev client), your change is kept and only the removed slugs are added
back. If the loader itself was killed, the next run restores first, or run
`--restore` by hand.

**Test-session plugin set.** Before launch, the loader also applies
`scripts/test-session-plugins.conf` to every user profile under
`~/.runelite/profiles2/` (never `$rsprofile`): turning noisy plugins off,
keeping XP Tracker and every plugin loaded in this run on (key derived from
each plugin's `@PluginDescriptor`), and unticking Shortest Path's sidebar
panel. Every previous value — or `ABSENT` — is recorded to
`~/.runelite/dev-loader/test-set-state.tsv` before writing, then restored
byte-for-byte on client exit (deleting keys that were absent) or recovered on
the next run / `--restore` after a crash. Pass `--no-test-set` to skip this, or
`--dry-run` to preview every change without writing. See
[docs/test-session-plugins.md](docs/test-session-plugins.md) for the full list
and rationale.

**RuneLite account.** The dev client runs with
`--sessionfile dev-loader/session`, a session file of its own, so it is not
logged in to your RuneLite account. A synced profile whose revision differs
from the cloud's is replaced by the cloud copy at startup, which would undo
the Hub change, and anything the dev client changed would be pushed up.
`--keep-session` turns this off. This has nothing to do with the Jagex login.

**Jagex account login** works as it does for each plugin's `./gradlew run`:
either the client's Jagex account panel, or credentials written once by the
Jagex launcher started with `--insecure-write-credentials`
([RuneLite wiki: Using Jagex Accounts](https://github.com/runelite/runelite/wiki/Using-Jagex-Accounts);
`group-ironman-plugin/SETUP.md`).

### Where the RuneLite facts come from

Checked against `runelite-parent-1.13.6`, `runelite-client/src/main/java/net/runelite/client/`:

| Fact | Source |
| --- | --- |
| Developer mode loads every `*.jar` in `~/.runelite/sideloaded-plugins` | `plugins/PluginManager.java:79`, `:266-301` |
| Each sideloaded jar gets a classloader with no parent for scanning, so every plugin class in it loads: a shadow jar would load the whole client again. Hence plain `jar` | `plugins/PluginClassLoader.java` (constructor) |
| Installed Hub plugins are the CSV `runelite.externalPlugins` | `externalplugins/ExternalPluginManager.java:81`, `:398-420` |
| Profiles are `profiles2/<name>-<id>.properties`, listed in `profiles.json` | `config/ProfileManager.java:57-58`, `:237` |
| The on/off key is `runelite.<plugin class, lower case>`, the same for the Hub and dev copies, so it cannot switch off only one | `plugins/PluginManager.java:487-516` |
| A synced profile is replaced by the remote one when revisions differ; with no session nothing is fetched | `config/ConfigManager.java:497-513`, `:697-746` |
| `--sessionfile`; a relative path resolves under `~/.runelite` | `RuneLite.java:190-193`, `:392-408` |

Not verified: whether Gradle's `run --args` replaces or appends to the args in
`build.gradle`. The loader passes the full set (`--developer-mode --sessionfile
...`, plus `--debug` when requested), which is correct either way. Nothing here
has been run against a live client yet: see the test plan in the PR.

### The sidebar order is never touched

RuneLite saves the sidebar order you drag in the active profile
(`runelite.sidebarOrder`, `runelite.sidebarSide`, and Sidebar Favorites'
`sidebarfavorites.*`). No plugin has a "Sidebar position" setting any more
(lesson 20), so that drag order is the only control. The loader never writes,
drops, reorders or resets those keys, and the ship-dev builder carries them
through from your profile byte-for-byte. `scripts/sidebar-lock.sh` guards them:

```sh
scripts/sidebar-lock.sh save                # active profile -> ~/.runelite/dev-loader/sidebar-lock-<stamp>.properties
scripts/sidebar-lock.sh restore [LOCK_FILE] # newest (or given) lock file -> active profile
```

`restore` refuses while a RuneLite client runs, does nothing when the profile
already matches, prints only key names and what happened to each, and touches
no other key. Tests: `tests/sidebar-lock.test.sh`.

### Tests

```sh
bash tests/dev-loader.test.sh            # ONLY=test_name to run one, TRACE=file for bash -x
bash tests/sidebar-lock.test.sh          # save / restore of the sidebar order
bash tests/perf-summary.test.sh          # JFR summary + live streaming tests
```

Temp HOME, fake plugin repos with a bare `origin`, and fakes for `gradlew`,
`fzf`, `gh`, `pgrep`, `pbcopy` and `staypoint`. Passes on macOS `/bin/bash`
3.2 and on Homebrew bash 5.

## The ship-dev profile

`scripts/build-ship-dev-profile.sh` builds one RuneLite profile, `ship-dev`,
so every plugin we build is on and configured the way the Board runs it:

- **Our plugins** (GIM Utilities, Combat & Skilling Vitals, Quest Route, Bank
  Views, Return Sets, Player Compare, Build Guard): every key of their config
  groups, plus their on/off keys, from the Board's export. All forced ON. The
  group names are read from each plugin's `@ConfigGroup` source, not hardcoded.
- **Everything else** (core RuneLite, Hub plugins, keybinds, layout): from the
  base profile, the other player's export. With no `--base`, the Board's own.
- **GIM Discord webhook keys are included** (Board's choice).
- **Override:** Combat & Skilling Vitals "Follow game volume"
  (`alertFollowGameVolume`) = off.
- **Never copied** (names listed, values never printed): the `rsprofile` group
  (display name, account hash, type), every `<group>.rsprofile.<id>.<key>`
  account-scoped key, and, outside our plugins' groups, any key whose last
  segment looks like a credential (password, token, secret, session, login,
  username, email...). RuneLite itself stores no password or token as a config
  key; the pattern guards Hub plugins. It is not applied inside our own groups,
  so settings like `skillingSessionCount`, `skillingSessionReset` and
  `autoResetSession` are kept.
- **`pairingToken` is excluded** even though it sits in one of our plugins: it is
  a pairing secret, not a setting. Re-pair on the new profile. The list is
  `OUR_SECRET_KEYS` in the script.

```sh
# see counts per group and every excluded key name; writes nothing
scripts/build-ship-dev-profile.sh --board /Users/Shared/RuneLite/GroupShip.properties --dry-run

# build; add --base <groupmate>.properties once it arrives
scripts/build-ship-dev-profile.sh --board /Users/Shared/RuneLite/GroupShip.properties
```

Output is `~/.runelite/ship-dev/ship-dev.properties` (folder 700, file 600). It
holds the webhooks, so the script refuses any `--out-dir` under `/Users/Shared`
or inside `DEV_LOADER_SHARE_DIR` / `RL_SHARE_DIR`. Import: Profiles -> Import,
pick the file, switch to `ship-dev`.

| Fact | Source (runelite/runelite master) |
| --- | --- |
| Plugin on/off key = `runelite.<configName, else class simple name, lower case>` | `plugins/PluginManager.java` `setPluginEnabled`; `RuneLiteConfig.GROUP_NAME = "runelite"` |
| `rsprofile` group, `displayName`, `accountHash`, `type`; scoped key `<group>.rsprofile.<id>.<key>` | `config/ConfigManager.java` `RSPROFILE_*`, `getWholeKey` |

Not verified: the exact wording of RuneLite's Profiles import button, and that
the imported profile takes its name from the file name. Nothing here has been
run against a live client or the Board's real export: the run sandbox could not
read the Board's profile or the plugin repos.

```sh
bash tests/build-ship-dev-profile.test.sh
```

## Licence

BSD-2-Clause.
