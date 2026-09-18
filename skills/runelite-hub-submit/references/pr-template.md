# The submission PR body

The structure Combat Vitals used. It merged with no requested changes, which
is weak evidence — nobody said the body helped, only that nothing about the
submission needed fixing.

Write it **last**, from the code at the submitted commit.

## Structure

1. **One paragraph: what it is.** Then links to the repo and its README.

2. **Why this isn't a PR to an existing plugin.** The Hub README asks
   contributors to extend existing plugins rather than fragment the ecosystem.
   Answer it before it is asked. Name the closest alternatives *honestly*,
   including the one that is genuinely good, say what it cannot do, and why
   bolting your feature onto it would be the wrong shape.

3. **What it does.** Short, user-facing. Not a class listing.

4. **Any measurement work**, with method and numbers. This is the section that
   distinguishes a plugin making a claim from a plugin making a promise, and
   it is cheap for a reviewer to check.

5. **Compliance.** The gate in code terms, the off switch, and what you
   deliberately did *not* build with the rule each would have brushed. If your
   plugin makes an outbound request, this is where its single-sentence gate
   goes — `event.getSource() == client.getLocalPlayer()`, cached, switchable
   off. A reviewer who has to derive that themselves may not bother.

6. **Technical.** Dependencies (ideally "none"), Java version, build type,
   licence, threading model, test count.

## Keeping it accurate

Combat Vitals' body claimed `shutDown()` "unregisters the renderable draw
listener" — true when written, false by the submitted commit, which had
removed hooks entirely.

**Decided: left as-is rather than edited.** The follow-up comment already
stated the listener was removed, so a reviewer reading the thread in order got
the correction; the stale line understated the review surface rather than
overstating it; and silently editing a description hours after the bot has
pinned the commit reads worse than the inaccuracy does.

The rule is upstream of that decision: **write the body last.** A late cut is
exactly when the description goes stale.

## If a reviewer asks for changes

That is a seven-day timer (see `timing.md`). Push a commit to the plugin repo,
then update `commit=` in `plugins/<slug>` on the same PR branch. Do not open a
new PR — the README asks for everything to stay in one.
