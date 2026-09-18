# What the Hub queue actually does

Every number here is measured. Tags: **[measured]** with the date,
**[sourced]** from Hub config or docs, **[inferred]** where it is a reading
that fits rather than a fact.

## The one data point with a full outcome **[measured 2026-09-16]**

Combat Vitals, `runelite/plugin-hub` PR #15924:

- opened 2026-09-02, CI green in under a minute
- **merged 2026-09-16 20:02:57Z — 14 days**
- merged by `app/runelite-github-app`
- **zero human reviews. Zero requested changes. Zero comments from a
  maintainer.** No `waiting for author` label was ever applied.
- live in the Hub index shortly after, with installs accruing from day one

So: a clean submission can merge with no human ever saying anything to you.
Fourteen days of silence was not the queue ignoring it, and there was no point
at which a different action on our side would have helped.

## The distribution **[measured 2026-09-16]**

Of 82 new-plugin PRs merged in the ten days to 2026-09-16:

- **15 waited more than 5 days**
- the longest, RuneCards, waited **39.9 days**
- many merged same-day: 34 minutes, 36 minutes, 1h39m

Two populations, not one. Reporting only the median produces a number that
describes neither.

### Three measurement mistakes, each of which hid the slow tail

Recorded because they are easy to repeat and all three flatter the answer:

1. **Reporting the median without noting the two populations.** Produces
   "you're being passed over" from data that says no such thing.
2. **`gh pr list --limit 500` sorts by creation date.** Old-but-recently-merged
   PRs fall outside the window entirely. Gave a false maximum of 12.1 days.
3. **`--search "merged:>=..." --limit 200` truncates silently at 200.** Gave a
   false maximum of 4.7 days.

**Rule: a result set sitting exactly at your limit is truncated. Raise the
limit and check whether the answer moves.**

## The queue is not FIFO **[measured 2026-09-04]**

At 30h41m old, #15924 had no reviewer, no label and no human comment. In that
window 54 PRs merged, four of them brand-new plugin submissions opened *after*
ours:

| PR | Opened | Waited | Plugin |
|---|---|---|---|
| 15927 | 10 min after ours | 12h30m | crab-trapping-helper |
| 15976 | next day | 1h39m | retro-npc-swapper |
| 15996 | next day | 34m | rapid-warning |
| 15998 | next day | 36m | max-cape-nice |

**[inferred]** The four that sailed through are small, cosmetic or QoL, and
obviously rule-safe on sight. Combat Vitals carried an outbound network call,
PvP-facing rendering, and a compliance argument that had to be *read* before
it could be agreed with. Against the Hub's stated bar — *"if it is difficult
for us to ensure the plugin isn't against the rules we will not merge it"* —
that is the kind of submission that waits for a reviewer with context and
time, rather than the next one with five spare minutes.

Still unconfirmed. It is the reading that fits, and this file should say so
until a reviewer replaces it with a fact.

## Rejection is not the fast path **[measured 2026-09-03]**

Of 60 closed Hub PRs in a 27-hour window, five closed unmerged — and **every
one was closed by its own author**, not a maintainer. Zero maintainer
rejections in the window. One author closed and reopened three times before
merging.

So "most rejections are immediate" is not supported. Do not read a fast close
as the only rejection mode, and do not read its absence as approval.

## What to actually do while waiting

Nothing. The only actionable signals are:

- a **reviewer comment** — respond
- the **`waiting for author` label** — seven days, no grace period
- the PR **closing**

Everything else, including being overtaken repeatedly by simpler plugins, is
the normal shape. Poll every 30 minutes at most; the useful events are rare
and the watcher exists so you do not have to think about it.
