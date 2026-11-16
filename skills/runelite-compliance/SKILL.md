---
name: runelite-compliance
description: Use BEFORE designing or building any RuneLite plugin feature - checks a feature idea against Jagex's third-party client guidelines and RuneLite's rejected-features list, finds precedent, and returns a verdict. Also use when reviewing an existing plugin for Plugin Hub compliance.
---

# RuneLite Plugin Hub compliance

A plugin is rejected for **what it does**, not for how it is written. Bad code
gets review comments; a forbidden feature gets closed. So the verdict comes
first, before any code exists to be attached to.

**Announce it:** "Using runelite-compliance to check <feature> against the Hub
rules."

## The rule

Every feature needs two things written down before it is built:

1. **The rule it lands near.** Not "it seems fine" — the specific line in the
   forbidden list it is closest to, and why it falls on the allowed side.
2. **A precedent.** Something in the base client, or an accepted Hub plugin,
   that already does this. A feature with no precedent and no clean rule is
   not a feature yet.

Write both into `BRIEF.md` Phase 0. Six months on, "we never thought of it"
and "we checked and it is banned" look identical, and only one is safe to
revisit.

## Process

1. **Read the list.** `references/forbidden-features.md` in this skill is the
   full set, grouped, with the reasoning. Read the group your feature touches,
   not just the one-liner.

2. **State the feature in terms of the information it gives the player**, not
   in terms of the UI. "An overlay showing opponent health" is a UI. "Telling
   the player how close their PvP opponent is to death" is the feature, and it
   is the second phrasing the rules are written against.

3. **Search for precedent** — `references/precedent-search.md` has the method.
   Base client source first, then merged Hub plugins, then closed Hub PRs.
   Closed PRs are the most informative and the least read.

4. **Give a verdict per feature**, one of:
   - **allowed, with precedent** — name it.
   - **allowed, no precedent** — say what makes it clearly outside every rule.
     Expect to defend this in the PR.
   - **restricted** — allowed only in a narrower form. State the narrower form.
   - **forbidden** — name the rule. Do not propose a workaround: a feature
     reached by a different route is the same feature, and the rules are about
     the information reaching the player.

5. **Record the cuts.** Features rejected at this stage go in `BRIEF.md` under
   "deliberately not built", with the rule. This is what stops the same idea
   being re-proposed every few months.

## The traps that are easy to miss

**Local storage does not make it allowed.** "No PvP target scouting
information" is about the information existing, not about a server holding it.
A fight log kept in `.runelite/` is still target scouting.

**The blanket policies are not negotiable.** New high-end PvM boss plugins are
not accepted as a category, regardless of quality. Neither are plugins whose
entire function depends on player-provided IDs.

**Restricted is not forbidden, and the difference is the whole design.** Combat
Vitals shows opponent health — allowed, because the base client's Opponent
Information plugin does. It does not show time-to-kill against a player —
forbidden, because that is target scouting. Same data, different feature.

**Reflection is an automatic rejection, and it is how plugins talk to each
other.** Any design that wants to read another plugin's state will reach for
`Class.forName` within an hour. The compliant channel is
`net.runelite.client.events.PluginMessage`, and only when the other plugin has
an `onPluginMessage` receiver (Shortest Path does; Quest Route, GIM Utilities
and Combat Vitals all route through it). With no receiver, the answer is an
upstream PR adding one, or not depending on that plugin.

## Checking an existing plugin

`scripts/preflight.sh` greps for the mechanically detectable violations —
reflection, subprocesses, forbidden HTTP clients, blocking shutdowns, menu and
widget writes, `java.io.File` / `RUNELITE_DIR` / `getResource(` (Filepath API,
plugin-hub#20149), tracked agent files and the 200k-token limit. Every
compliance finding a reviewer has actually raised is in `LESSONS.md`; a new
one goes there too. Run it, then read every WARN by hand: a `setAction` call is
sometimes fine and sometimes the reason a plugin is rejected, and no grep can
tell which.

It cannot judge features. That part is this skill, applied to `BRIEF.md`.
