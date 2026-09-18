# RuneLite API traps

Behaviours that are surprising, expensive to discover, and silent when you get
them wrong. Each was found the hard way in a real plugin.

## Talking to another plugin: `PluginMessage`, never reflection

Reaching into another plugin's classes means reflection, which is an automatic
rejection. The sanctioned channel is `net.runelite.client.events.PluginMessage`,
whose javadoc says exactly what it is for: *"An event pluginhub plugins can use
to send data to each other."*

```java
eventBus.post(new PluginMessage("shortestpath", "path",
    Map.of("start", playerWorldPoint, "target", destination)));
eventBus.post(new PluginMessage("shortestpath", "clear"));
```

It works because the event class lives in `runelite-client`, so both plugins
already have the type, and the payload is a plain `Map<String, Object>` — no
custom class ever crosses a classloader boundary.

Receiving is an ordinary subscriber that gates on the namespace:

```java
@Subscribe
public void onPluginMessage(PluginMessage event)
{
    if (!"my-namespace".equals(event.getNamespace())) { return; }
    ...
}
```

**Before designing an integration, check whether the target plugin has an
`onPluginMessage` receiver at all.** Shortest Path does. Quest Helper posts
messages but (as of this writing) has no receiver, which is the entire reason
a bridge to it is tempted into reflection. The fix for that case is an
upstream PR adding the receiver, not reflection on your side.

Verify the namespace and key strings against the **compiled artifact**, not
the GitHub source — `javap -c -p` against the jar in `~/.runelite/plugins/`
or the Gradle cache. Source can be ahead of, or behind, what is installed.

## Config is scoped two different ways, and the obvious one is usually wrong

`ConfigManager.getConfiguration` / `setConfiguration` read and write the
active **RuneLite profile**'s properties file under
`~/.runelite/profiles2/*.properties`. One file per RuneLite profile, shared by
whichever RuneScape account happens to be logged in.

`getRSProfileConfiguration` / `setRSProfileConfiguration` key off
`ConfigManager.getRSProfileKey()`, derived from the logged-in account's hash,
and follow that account even under a different RuneLite profile.

**Anything belonging to a character — gear, progress, goals, per-account
state — needs the RSProfile pair.** The plain pair lets a second account,
logged in later under the same profile, see and silently overwrite the first
account's data. It fails quietly and only for people with alts, which is to
say you will not see it and your users will.

*Source: `questpath-plugin` `LoadoutStore`.*

## Boosted level and real level are both one call away

`getBoostedSkillLevel` is what the stats tab shows right now, potion included.
`getRealSkillLevel` is what the account actually is.

Most content requirements check the real level; a few explicitly allow a
boost. Reading the wrong one tells a player they qualify for something they
cannot enter, which they discover by walking there.

Hold both, make the caller choose.

## The bank is unknown until it has been opened

The client does not hold bank contents until the bank has been opened this
session. A plugin that reports `0` for an unopened bank is stating something
it cannot support, and the player acts on it.

Track "seen" separately from "empty" and render them differently. They lead to
opposite actions.

*Source: `questpath-plugin` `OwnedItems`.*

## Health is broadcast as a quantised ratio, not a value

The server sends

```
healthRatio = 1 + (healthScale - 1) * health / maxHealth
```

with integer division, forcing `healthRatio = 0` when `health = 0`. Inverting
it gives a **range**, which collapses to one value only when
`maxHealth <= healthScale`.

Measured, for Combat Vitals: `healthScale` is **30** for every actor. So NPCs
at or under 30 max hitpoints resolve exactly and players never do. The bar
also lags healing by about two game ticks and up to four; worst observed
staleness was 19 hitpoints.

Those numbers are measurements, not estimates. Re-measure before restating
them; the method is in that repo's `BRIEF.md` Phase 0.5.

`template/modules/pure-logic/HealthRecovery.java` is the inversion, tested.

## Widget lookups take a component id, not arithmetic

```java
client.getWidget(InterfaceID.DomEndLevelUi.LOOT_VALUE)   // yes
client.getWidget(INTERFACE_ID, CHILD_ID)                 // no
```

Combining interface and child ids by hand is explicitly called out in
`AGENTS.md`, and the gameval constants move between client versions in ways
hand-computed ids do not survive.

## The okhttp callback is not on the client thread

`enqueue()` runs the callback on okhttp's pool. Touching `Client` from there
is a race. Hop back with `clientThread.invoke(...)`.

Related, and easy to get backwards: `clientThread.invoke` is *not* reflection,
despite matching a naive grep for `.invoke(`. A compliance scan that flags it
is a scan people learn to ignore.

## The developer client needs an export reopened on macOS

RuneLite's `OSXFullScreenAdapter` extends `com.apple.eawt.FullScreenAdapter`,
and `java.desktop` stopped exporting `com.apple.eawt` to the unnamed module
after Java 8. Without

```groovy
jvmArgs "--add-exports", "java.desktop/com.apple.eawt=ALL-UNNAMED"
```

`./gradlew run` dies at startup with `IllegalAccessError`, on macOS only.

This is dev-only: the Hub packager replaces `build.gradle` at submission
because `build=standard`. Which is exactly why someone eventually deletes the
line as unnecessary — it is in the template with a comment saying not to.

## Two clients at once need two homes

RuneLite derives `RUNELITE_DIR` from `user.home`, so

```sh
./gradlew run -PaltHome=/path/to/alt-home
```

gives a second client its own `.runelite`: separate credentials, config and
output. Needed for any measurement involving two accounts.
