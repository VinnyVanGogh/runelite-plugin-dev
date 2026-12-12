# RuneLite Plugin Development — Agent Guidelines

## Logging

- Use `log.debug()` for developer/diagnostic logging.
- Do not use `log.info` for per-frame or per-event logging - RuneLite runs at INFO level in production, so high-frequency info logs will pollute user logs. `log.info()` is fine for one-time startup/shutdown messages or infrequent events.

## Threading & Concurrency

- Never use `Thread.sleep()`.
- Never block on `shutDown()` or `startUp()` — don't call `executor.awaitTermination()` in shutdown, just use `shutdownNow()`.
- Never do blocking network IO or disk IO on the client thread. The OkHttp thread pool can be used for blocking network requests.
  If you need to call back into `client` from the okhttp threadpool, such as from the response queued with `enqueue()`, use `clientThread.invoke()`
- Explicitly cancel scheduled tasks (e.g. `ScheduledFuture`) on shutdown, in addition to shutting down the executor.
- For batching async work, use `CompletableFuture.allOf()` — not `CountDownLatch`.
- If you must use `Process.waitFor()`, always pass a reasonable timeout.

## Performance

- Don't scan the entire scene every tick or frame. Use events such as object and npc (de)spawn to track what you care about and maintain your own collection.
- Keep the computations in Overlays, which are run each frame, to a minimum.
- **Performance budgets are part of done** (`docs/PERFORMANCE.md`): client thread under 1 ms average / 5 ms maximum per tick, overlay under 0.5 ms at p95, event-thread stall under 100 ms. Wrap every GameTick handler, event subscriber, overlay `render`, panel rebuild and lookup queue in `PerfProbe`, add a `*PerfTest` (extends `PerfHarness`) for each heavy path, and check `./gradlew runLowEnd` / `perfReport` before calling a change done. Monitoring code lives in `src/test` only: `java.lang.management` in `src/main` fails `HubRulesTest`.

## Overlays: no stock look (hard rule, Board 2026-12-10)

- **Every overlay uses the plugin's own overlay style** (`OverlayTheme` from `--with overlay`, or GIM's `OverlayStyle`). Never ship RuneLite's stock look: no bare `OverlayPanel` / `PanelComponent` / `TitleComponent` / `LineComponent`, and no plain white `renderTextLocation` text (`Color.WHITE`, a static-imported `WHITE`, `new Color(255, 255, 255)`, or a variable set to one of those).
- Framing the stock components with the plugin's style (GIM `OverlayStyle.frame`) is the accepted pattern. A class that uses a stock component (`OverlayPanel` included) must also call `OverlayStyle.x` or `OverlayTheme.x`; an import or a name in a string or comment does not count.
- `OverlayRulesTest` fails the build on a violation and is the real gate; `scripts/preflight.sh` warns on the same early. White passed through a helper method is not caught by either: review it by eye. Why: the Board: "None of it should be the stock panel component; it should all be using our overlays."

## API Usage

- Use `net.runelite.api.gameval` package constants — `ItemID`, `InterfaceID`, `ObjectID`, etc. Never hardcode magic numbers when gameval constants can be used instead.
- Use `LinkBrowser` to open URLs, not `java.awt.Desktop`
- When looking up Widgets, pass the component ID from gamevals (eg `client.getWidget(InterfaceID.DomEndLevelUi.LOOT_VALUE)`) - do not manually combine interface + component child IDs.
- Use of Java reflection is forbidden.

## HTTP & JSON

- Use OkHttp for all HTTP requests. `@Inject OkHttpClient` to get the HTTP client. Do not use `HttpURLConnection`, `java.net.http.HttpClient`, or Apache HttpClient.
- Use `@Inject Gson` to get a Gson instead, never create your own from scratch. You can use `.newBuilder()` to create one derived from the base `Gson.`
- Do not add transitive dependencies from `runelite-client` directly to `build.gradle`, such as gson, guice, or okhttp.
- Never execute okhttp calls on the client thread. Prefer using `enqueue()` which places the request on the okhttp threadpool.

## File I/O

- **New Plugin Hub plugins must use the Filepath API** (reviewer on runelite/plugin-hub#20149). Never `java.io.File`, `new File(...)` or `RuneLite.RUNELITE_DIR`: `HubRulesTest` fails the build on all three.
- `@PluginDescriptor(internalName = "<slug>")` (the scaffold sets it), then `getPluginDirectory()` returns a `net.runelite.client.util.Filepath` for `.runelite/plugin-data/<slug>`. `--with storage` adds a helper with an atomic write.
- Moving an existing plugin's folder: `legacyDataDirectory = "<old folder under .runelite>"` on the descriptor; RuneLite moves it on first use.
- For user-picked files use `Filepath.Chooser`, not `JFileChooser`.
- Needs runelite-client 1.13.x or newer.

## Config

- Config group names must be specific — e.g. `"deadman-prices"`, not `"deadman"`.
- Never rename a config key or config group without providing a migration. Renaming silently resets users' saved settings.
- If you add a `@ConfigItem` that toggles a feature involving a third-party server, it must:
  - Be **disabled by default** (opt-in)
  - Have a `warning` field set to: `"This feature submits your IP address to a 3rd-party server not controlled or verified by RuneLite developers"`

## Plugin Setup & Packaging

- Rename everything from the template. Do not leave `com.example`, `ExamplePlugin`, `ExampleConfig`, or `example` as the config group. Rename the package path, class names, config group, `build.gradle` group, `settings.gradle` project name, and `runelite-plugin.properties`.
- Do not include a `META-INF/services/net.runelite.client.plugins.Plugin` file.
- Do not commit build artifacts — no `.class` files, `out/` directories, or `.tmp` directories.
- `build.gradle` must target Java 11** and match the structure of the example-plugin template.
- Retain a permissive license, such as BSD-2.
- Keep agent files (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `.staypoint/`) out of the published repo; the scaffold's `.gitignore` lists them and `scripts/preflight.sh` fails if one is tracked.
- Stay under 200k tokens of main code: the Hub's automatic review skips larger plugins. `python3 tools/tokens.py` (warns from 190k).

## Resources & Assets

- Load resources with `getResourceAsStream`, never `getResource`, even to check a resource exists: the plugin runs from inside a jar. `HubRulesTest` fails the build on `getResource(`.
- **Tooltips wrap like a paragraph.** RuneLite shows a setting's description with no width, so a long one runs across the screen. Put a `<br>` at a word boundary every 50-60 characters in every `@ConfigItem`/`@ConfigSection`/`@PluginDescriptor` `description`, and build panel tooltips with `Tooltips.wrap(text)` (escapes `<`, `>`, `&`; never breaks a word). `HubRulesTest.tooltipsWrapLikeAParagraph` fails on a `description` or `setToolTipText` literal over 60 characters with no `<br>`.
- **Only draw glyphs the RuneLite font has.** RuneLite renders all Swing text in the RuneScape font, which lacks emoji, gears, arrows and most symbols: they show as a broken box. `HubRulesTest.stringLiteralsOnlyUseGlyphsTheRuneLiteFontDraws` checks every string literal in `src/main` with `FontManager.getRunescapeFont().canDisplayUpTo` and fails naming the file, line and string. Use ASCII words or a bundled icon instead. A literal never shown in Swing may carry `// glyph-ok` on its line. Every plugin inherits this because the test ships in the template.

- Optimize icon PNGs. Java loads images at full resolution in memory (`width × height × 4` bytes), so a seemingly small file can use significant memory.
- Ensure PNGs are actually PNGs — do not rename JPEGs or ICOs to `.png`.

## Cleanup

- Remove unused config classes, fields, and imports.
- Clean up subscriptions, listeners, and overlays in `shutDown()`.
- Do not mix code reformatting with feature changes in the same commit — it makes diffs unreadable for reviewers.

## Testing

You cannot verify plugin behavior yourself. Even if you have screen-capture or computer-use tools available, **do not use them to interact with RuneScape** — automating game input violates Jagex's third-party client guidelines and will get the user's account banned. Only the user can confirm a plugin works in-game.

After completing a task, do not declare it done. Instead:

1. Offer to launch RuneLite for the user by running `./gradlew run` from the plugin's root directory.
2. Instruct the user to follow the "Using Jagex Accounts" instructions found at https://github.com/runelite/runelite/wiki/Using-Jagex-Accounts to login to the development client.
3. Tell the user *what to test* — the specific behavior you changed, the golden path, and any edge cases worth exercising.
4. Wait for the user to confirm the feature works in-game before considering the task complete. A clean JVM start is not a passing test.

---

# Plugin Rules & Restrictions

Features that are **forbidden or restricted** in RuneLite hub plugins.
Sourced from [Jagex's Third-Party Client Guidelines](https://secure.runescape.com/m=news/third-party-client-guidelines?oldschool=1) and RuneLite's [Rejected or Rolled-Back Features](https://github.com/runelite/runelite/wiki/Rejected-or-Rolled-Back-Features).

**If your plugin does any of the things listed below, it will be rejected.**

## Forbidden Language Features

- All code must be Java 11 compatible
- No use of reflection
- No use of JNI or JNA
- No direct access to native memory access via Unsafe or LWJGL
- No executing external processes, including with Process or ProcessBuilder
- No downloading or dynamic loading of code, including classloading
- No runtime generation of code
- No use of Java (de)serialization

## Boss & Combat Restrictions

Applies to all bosses, Raids sub-bosses, Slayer bosses, Demi-bosses, and wave-based minigames (Fight Caves, Inferno, etc.):

- No next-attack prediction (timing or attack style)
- No projectile target/landing indicators
- No prayer switching indicators
- No attack counters
- No automatic indicators showing where to stand or not stand (manual tile marking is allowed)
- No additional visual or audio indicators of a boss mechanic, unless it is a manually triggered external helper
- No advance warning of future hazards (highlighting currently active hazards is OK)
- No "flinch" timing helpers
- No combat prayer recommendations
- No NPC focus identification (which player the NPC is targeting)
- No content simulation (e.g. boss fight simulators)

New high-end PvM boss plugins are not accepted as a blanket policy.

## PvP Restrictions

- No removing or deprioritising attack/cast options in PvP
- No opponent freeze duration indicators
- No PvP clan opponent identification
- No PvP loot drop previews
- No identifying an opponent's opponent
- No PvP target scouting information
- No player group summaries (attackable counts, prayer usage, etc.)
- No level-based PvP player indicators (highlighting attackable players or those within level range)
- No spell targeting simplification (removing menu options to make targeting easier)

## Menu Restrictions

- No adding new menu entries that cause actions to be sent to the server
- No menu modifications for Construction
- No menu modifications for Blackjacking
- No conditional menu entry removal based on NPC type, friend status, etc. (can be overpowered)

## Interface Restrictions

- No unhiding hidden interface components (special attack bar, minimap)
- No moving or resizing click zones for 3D components
- No moving or resizing click zones for combat options, inventory, equipment, or spellbook
- No resizing prayer book click zones
- No resizing spellbook components
- No removing inventory pane background or making it click-through
- No detached camera world interaction (interacting with the game world from a camera position that isn't the player's)

## Input Restrictions

- No injecting input events, including mouse and keyboard events
- No autotyping — plugins must not programmatically insert text into the chatbox input (includes pasting, shorthand expansion)
- No modifying outgoing chat messages after the user sends them

## Data & Privacy Restrictions

- No exposing player information over HTTP
- No crowdsourcing data about other players (locations, gear, names, etc.)
- No credential manager plugins that stores account credentials

## Content Restrictions

- No adult or overtly sexual content
- No plugins that use player-provided IDs for their entire functionality (causes moderation issues)
