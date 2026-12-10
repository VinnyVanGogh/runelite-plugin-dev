---
name: runelite-hub-submit
description: Use when submitting a RuneLite plugin to the Plugin Hub, or when tracking a submitted PR - covers the manifest, the pre-submission checklist, writing the PR body, the 7-day stale bot, what review actually looks like, and watching for the plugin going live.
---

# Submitting to the RuneLite Plugin Hub

**Announce it:** "Using runelite-hub-submit for <plugin>."

Run `scripts/preflight.sh --build` first. Everything below assumes it passes.

## 0. Required before any push: current docs, fresh screenshots

**Board 2026-11-21: no Hub submission (or update) goes out until the README and
SETUP.md describe the version being submitted and the screenshots were retaken
for it.** Mechanically:

```sh
python3 tools/hub_ready.py .     # exit 0 required; prints a numbered fix list
```

It fails when a README/SETUP image is missing or older than the last commit
touching a `*Panel*` / `*Overlay*` class, when a doc names a config key that is
not a `keyName` in the `@ConfigGroup` interface, or when a panel tab
(`addTab("X"` / `new MaterialTab("X"`) has no `docs/images/*x*` screenshot.
Paste its output in the PR / task comment.

Retake the shots with **computer use** where the run has it: `./gradlew run` on
the Board's Mac, log in via the saved launcher session, open each panel tab and
overlay state, capture, crop, save to `docs/images/<tab-slug>.png`. Request
access to the RuneLite/Java app only. Placeholder names only (`GIM1`, `GIM2`);
crop or redact anything else. **Never automate game input**. Computer use here
only drives the RuneLite window and takes screenshots. No computer use in the
run: write a numbered shot list (where to stand, what to open, file name) to
`docs/screenshots-todo.md` for the Board and stop; do not submit.

## 1. The manifest

The Hub repo holds one file per plugin at `plugins/<slug>`, no extension:

```
repository=https://github.com/<owner>/<repo>.git
commit=<full 40-char hash>
```

The branch workflow the Hub README endorses, which keeps updates to a one-line
diff:

```sh
git clone https://github.com/<you>/plugin-hub.git && cd plugin-hub
git remote add upstream https://github.com/runelite/plugin-hub.git
git fetch upstream
git checkout -B <slug> upstream/master
# write plugins/<slug>
git commit -am "add <slug>" && git push -f -u origin <slug>
```

**Everything stays in one PR.** The README asks for this explicitly: push new
commits to fix problems rather than opening a fresh PR.

## 2. Checklist

`scripts/preflight.sh` covers most of it mechanically. What it cannot check:

- [ ] The plugin repo is **public**
- [ ] `icon.png` at the repo root, **max 48×72 px**, a real PNG, optimised
      (Combat Vitals: 48×48 RGBA, 1623 bytes)
- [ ] Resources loaded with `getResourceAsStream`, never `getResource` —
      plugins run from inside a jar and are never unpacked
- [ ] **Zero non-RuneLite dependencies.** Anything not transitive from
      `runelite-client` needs Gradle dependency verification with SHA-256
      hashes *that a maintainer verifies by hand*. The README says outright
      this "adds significantly to the amount of time it takes". Use RuneLite's
      own utilities instead — `WildcardMatcher` rather than a matcher library.
- [ ] `CLAUDE.md`, `AGENTS.md`, `.claude/` and other agent scaffolding kept
      out of the published repo (the template's `.gitignore` lists them;
      `preflight.sh` fails if one is tracked)
- [ ] No third-party account names in screenshots or committed data:
      placeholders like `GIM1` / `Member 1`
- [ ] Files on disk through the **Filepath API**, never `java.io.File` or
      `RuneLite.RUNELITE_DIR`. A reviewer on plugin-hub #20149: *"New plugins
      are required to use the Filepath API"*. `HubRulesTest` fails the build
      on both; see `LESSONS.md`.
- [ ] **Under 200k tokens.** The Hub's automatic review skips anything over
      200k tokens of code (comments, resources, tests and README do not
      count), which means waiting on a human instead. `python3 tools/tokens.py`
      counts; it warns from 190k and `--check` fails over 200k.
- [ ] Any third-party network call (a Discord webhook, an API that is not
      RuneLite's) carries **`warning=`** in the Hub manifest as well as the
      `@ConfigItem` warning string. See `references/manifest.md`.
- [ ] **`python3 tools/hub_ready.py .` passes**: README and SETUP.md current,
      screenshots retaken for this version, every panel tab shown (section 0)
- [ ] README short (what a player sees, settings, limits); setup and building
      in `SETUP.md`. Walkthrough text that names panel sections or buttons is
      checked by a test (Combat Vitals `PanelLayoutTest`).

### What `build=standard` actually means

The packager **replaces your `build.gradle` and `settings.gradle` at
submission time.** So:

- Pinning `runeLiteVersion` governs *local development only*. Keep the pin for
  local determinism and claim nothing more for it.
- Local-only build hacks are safe to keep, because they vanish at submission —
  the macOS `--add-exports`, the `-PaltHome` property.

## 3. Writing the PR body

Write it **last, from the code as it stands at the submitted commit** — not
from the code as it stood when you drafted. A late cut is exactly when the
description goes stale, and once a PR is public the cheap fix stops being
cheap. `references/pr-template.md` has the structure and the worked example.

The section people skip and shouldn't: **"why this isn't a PR to an existing
plugin."** The Hub README asks contributors to extend existing plugins rather
than fragment the ecosystem, so answer it before it is asked. Name the closest
alternatives honestly, including the one that is genuinely good.

## 4. What review actually looks like

**The automated checks are not review.** `build` runs the packager against your
pinned commit; `RuneLite Plugin Hub Checks` is a separate bot that can post
"Changes are needed."; `upload` only runs on merge and shows as SKIPPED. All
green in about a minute means it compiled and passed automated policy checks.

The bot also posts two comments on a new submission: a link to your repo at the
submitted commit, and an internal Discord routing link for reviewers. **That
Discord link is internal and you cannot use it** — the comment says so. The
public route is `discord.gg/mePCs8U`, from the plugin-hub README badge.

### The stale bot will close your PR

`.github/workflows/stale.yml`:

- `only-pr-labels: waiting for author`
- `days-before-pr-stale: 7`
- **`days-before-pr-close: 0`**

Runs daily at 17:08 UTC. If a reviewer applies **`waiting for author`**, you
have seven days and then it closes with no grace period.

**The rule: the moment a reviewer asks for anything, that is a seven-day
timer, not a conversation.** Watch for the label, not only for comments.

### Timing

`references/timing.md` has the measured distributions. The short version:

- The queue is **not FIFO**. Simpler plugins opened days later will merge
  ahead of you, repeatedly, and this is the normal shape rather than a warning.
- Silence in the first week carries almost no signal. Combat Vitals merged at
  **14 days with zero human reviews and zero requested changes.**
- Measure your wait against *comparable* submissions. A cosmetic plugin
  merging in 34 minutes says nothing about a plugin with a compliance surface.
- The real signal is a reviewer comment or the `waiting for author` label.

## 5. Watching it

```sh
scripts/hub-watch.py --init          # writes .hubwatch.json
scripts/hub-watch.py --test-notify   # prove the alert path works
scripts/install-watcher.sh           # launchd agent, polls every 30 min
scripts/pr-dash.py                   # live terminal dashboard
```

**Prove the alert path before trusting its silence.** A watcher that cannot
notify is indistinguishable from a watcher with nothing to report, and you
find out which one you have at the worst possible moment.

Use `--peek` when checking by hand: it prints without writing state, so a
manual check cannot swallow a change the background watcher has not yet
notified you about.

### Merged is not live

A merged PR still has to build on the Hub's own infrastructure. The only thing
that proves it did is the plugin appearing in the Hub's index:

```sh
VERSION=$(curl -s https://raw.githubusercontent.com/runelite/plugin-hub/master/runelite.version)
curl -s "https://api.runelite.net/runelite-$VERSION/pluginhub" | python3 -c \
  "import json,sys; print(json.load(sys.stdin).get('<slug>', 'not live yet'))"
```

The value is the install count. `hub-watch.py` tracks this as a distinct state
and notifies on the transition.

### One more thing to check before submitting

**Is the slug already taken?** The index above is also the name check. A name
collision is found at review otherwise, after the manifest is written and the
config group is frozen.

## 6. After it merges

- Update `CLAUDE.md`: the config group and every `keyName` are now genuinely
  frozen, and any measured claim in the README is now a published promise.
- Updating the plugin is a one-line change to `commit=` in the same manifest
  file, as a new PR. **One PR per plugin at a time**: never bundle two
  plugins' manifests in one PR, and never open a second PR for a plugin whose
  first is still open; push to the open one.
- A Hub review comment is a lesson. Add it to the template in the same task or
  file a follow-up (rule in `CLAUDE.md`, ledger in `LESSONS.md`).
