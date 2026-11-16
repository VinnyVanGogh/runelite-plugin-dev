# Engineering conventions, with the code

The longer form of the conventions in `SKILL.md`.

## The tick snapshot

```java
/** Replaced wholesale each tick, never mutated, so readers see one moment. */
@Getter
private volatile Readout readout;

@Subscribe
public void onGameTick(GameTick tick)
{
    readout = buildReadout();   // all the work happens here
}
```

and in the overlay:

```java
@Override
public Dimension render(Graphics2D g)
{
    final Readout readout = plugin.getReadout();   // read, do not compute
    if (readout == null) { return null; }
    ...
}
```

`volatile` rather than a lock: the field is only ever replaced, never mutated,
so a reader either sees the old snapshot or the new one and never a half-built
one. A lock here would be contention on the render path for no benefit.

Returning `null` from `render` draws nothing at all, rather than an empty
bordered box hanging on screen.

## Pure logic, and what its tests look like

The pattern that makes a plugin testable without a game:

```java
/** Pure arithmetic — no client, no state, fully unit testable. */
final class HealthRecovery
{
    static Range recover(int healthRatio, int healthScale, int maxHealth) { ... }
}
```

Its test does three things worth copying:

1. **Pins expectations to measurements**, not to what the implementation
   returns:

   ```java
   // Measured: Guard, maxHealth 22, healthScale 30, ratio 20.
   HealthRecovery.Range r = HealthRecovery.recover(20, 30, 22);
   assertTrue("maxHealth <= healthScale must resolve exactly", r.isExact());
   ```

2. **Re-implements the other side** so the inverse is checked by round-trip
   rather than by agreeing with itself:

   ```java
   private static int serverRatio(int health, int healthScale, int maxHealth)
   {
       return health <= 0 ? 0 : 1 + (healthScale - 1) * health / maxHealth;
   }
   ```

3. **Sweeps the whole input domain**, which is only possible because the
   domain is small and the function is pure.

## Ranges, not guesses

```java
/**
 * The value that minimises worst-case error, not the most likely value.
 * Every health in the range is equally consistent with the observation;
 * this one is simply never wrong by more than half the range's width.
 */
int midpoint() { return (min + max + 1) / 2; }
```

Showing a midpoint is fine. Showing it *as if it were exact* is not. Where the
client already knows the true value — the user's own hitpoints from the orb —
use it directly and never route it through the recovery, because printing a
guess in place of a fact undermines the only real claim the plugin makes.

## startUp / shutDown symmetry

```java
@Override
protected void startUp()
{
    overlayManager.add(overlay);
    keyManager.registerKeyListener(hotkey);
}

@Override
protected void shutDown()
{
    overlayManager.remove(overlay);
    keyManager.unregisterKeyListener(hotkey);
    future.cancel(true);        // cancel scheduled work explicitly...
    executor.shutdownNow();     // ...as well as shutting the executor down
}
```

Never `awaitTermination` here. `AGENTS.md` is explicit, and a blocking
`shutDown` hangs the client's plugin panel.

## Files on disk: the Filepath API only

`@PluginDescriptor(internalName = "<slug>")` (the scaffold sets it) and
`getPluginDirectory()`, which returns a `net.runelite.client.util.Filepath`
for `.runelite/plugin-data/<slug>`. `--with storage` adds the helper. Never
`java.io.File` or `RuneLite.RUNELITE_DIR`; `HubRulesTest` fails the build.
Migrating an old folder: `legacyDataDirectory = "<old folder>"`. Resources:
`getResourceAsStream`, never `getResource`. Source: plugin-hub#20149, GIM
`a4394ac`, CV `68131b6`.

## Login is a baseline, never progress

Logging in, hopping and reconnecting replay every `StatChanged` and varbit.
Treat those values as the starting point, not as gains:

```java
@Subscribe
public void onStatChanged(StatChanged e)
{
    if (!inGroup()) return;          // accounts outside the group: do nothing at all
    checkAccount(now());             // another account's levels are never this one's baseline
    if (gate.settling(now())) { baseline.record(e); return; }
    progress.judge(e);
}
```

- Re-baseline on every out-of-game state, on an account-hash change with no
  logout, and on `RuneScapeProfileChanged`.
- Values in the first few ticks after login only record (GIM `LoginGate`:
  `SETTLE_TICKS = 15`; CV waits for the 2nd tick like `XpTracker`).
- An account that is not part of the plugin's group posts, logs and syncs
  nothing.

Source: GIM `7db23f3` (switching accounts re-posted old diaries), GIM
`57965e7` (a non-member account posted to the group's Discord), CV `284e099`
("stopped" alert right after login).

## Discord webhooks

Group a member's posts of one kind into one message and edit it in place:
POST with `?wait=true` to get the id, then PATCH `/messages/<id>`; persist open
ids so a client restart keeps grouping. Values that net out (group storage)
show the net with both sides: `9,120 gp (deposited 9,300, took 180)`. Opt-in,
third-party warning on the toggle and `warning=` in the Hub manifest. Source:
GIM `d2c98dc`, `4355a04`.

## UI tests and README images

Drive Swing headless (GIM/CV `testkit/ui/SwingDriver`): no `Robot`, no window,
tests run with `java.awt.headless=true` (the template's `build.gradle` sets
it). HTML `JLabel`s collapse runs of whitespace, so assert on
`SwingDriver.plain(text)`, not the raw string (GIM `612f9b8`). README images
come from a `screenshots` Gradle task over made-up scenes, never a capture of
a real account. A README walkthrough that names panel steps is checked by a
test against the code (CV `PanelLayoutTest`).

## Voice clips

A line list (`lines.tsv`) plus bundled clips generated by
`tools/voice/generate_voice.py` (Kokoro `af_heart`, a synthetic voice). A test
fails when a listed clip is not in the jar (CV `VoiceLinesTest`), so no line
silently falls back.

## Logging

`log.debug` for anything per-event or per-frame. RuneLite runs at INFO in
production, so a per-event `log.info` fills users' logs with your plugin.
`log.info` is fine once at startup.

A failed network lookup is `debug`, not `warn`: it is a normal outcome on a
flaky connection.

## Commits

Do not mix reformatting with behaviour changes. `AGENTS.md` asks for this
directly, and a reviewer reading a 400-line diff to find the 6 lines that
matter is a reviewer who takes longer or misses something.
