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

Modules: `overlay`, `http`, `pure-logic`, `inventory`, `stats`. Each has a
`MODULE.md`. Planned ones are in `template/modules/BACKLOG.md`.

## The scripts

Vendored into every scaffolded repo, so they work with no shared paths.

| Script | What |
| --- | --- |
| `new-plugin.sh` | scaffold from the template |
| `preflight.sh` | audit for the mechanically detectable rejections |
| `hub-watch.py` | poll the PR *and* the Hub index; notify on macOS |
| `install-watcher.sh` | launchd agent, 30-minute polling |
| `pr-dash.py` | live terminal dashboard (textual) |

`preflight.sh` is calibrated against two real repos: it reports nothing on
Combat Vitals, which passed Hub review, and flags reflection and widget-action
writes on `questpath-plugin`, which would not.

### Merged is not live

A merged PR still has to build on the Hub's own infrastructure. The index at
`api.runelite.net/runelite-<version>/pluginhub` is what proves it did, and it
gives install counts. `hub-watch.py` treats that transition as its own state,
which is the one worth a notification.

## Licence

BSD-2-Clause.
