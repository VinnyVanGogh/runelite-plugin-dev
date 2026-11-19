# RuneLite Plugin Hub Idea Scan, Star Miners API & Donate Precedent (2026-11)

**Date:** 2026-11-18  
**Task:** `task-69784206` (`RUNELITE-360`)  
**Hub Snapshot:** `runelite-1.13.7` live Plugin Hub stats (`api.runelite.net/runelite-1.13.7/pluginhub`, 2,500+ active plugins) [1][2]  
**Compliance Standard:** `runelite-compliance` skill + [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md) (`R01`–`R26`) [3][4][5]

---

## 1. Executive Summary

We audited **51 RuneLite Plugin Hub plugins** against our 7-plugin portfolio (**GIM Utilities**, **Combat & Skilling Vitals**, **Quest Route**, **Player Compare**, **Bank Views**, **Return Sets**, **Build Guard**):

1. **All 11 Board-named plugins** (*On-Screen Notes*, *Rich Text Notes*, *Bank Notes*, *Resource Tracker*, *Goal Planner*, *Daily Goals*, *Goal Tracker*, *XP Goalz*, *Inventory Setups*, *Star Calling Assist / Star Miners*, *Emote Clue Items*).
2. **All Top 41 Plugin Hub plugins by active installs** (`#1 Quest Helper` at 542,800 installs through `#41 Loot Lookup` at 134,521 installs; `#23 Inventory Setups` at 213,341 overlaps the named list, yielding **40 additional top-installed plugins**).

### Key Answers Up Front

* **Star Miners Public API (`Star Calling Assist`, 92,999 installs):** **Yes — and an external consumer precedent already passed Hub review in 2026.** Star Miners exposes `https://public.starminers.site/crowdsource` (used by both `zodaz/star-calling-assist` [6] and the independent 2026 Hub plugin `Joonas8s/shooting-stars-commands` [7]) plus an unauthenticated web-map JSON feed at `https://map.starminers.site/data2` [8]. Under **Hub Rule R15**, **Combat & Skilling Vitals** may call `https://public.starminers.site/crowdsource` **without adding an install-time warning to the whole plugin**, provided the feed is **opt-in (`default false`)**, carries the exact `@ConfigItem(warning = "This feature submits your IP address to a 3rd-party server not controlled or verified by RuneLite developers")`, uses a player-supplied `Authorization` key (`secret = true`, free from `discord.gg/starminers` `/pluginkey`), sets a custom `User-Agent` pointing to `VinnyVanGogh/combat-vitals-plugin`, caches responses for 45–60s, and routes via `Shortest Path` (`PluginMessage`) rather than `client.hopToWorld` (which disqualifies automatic `reviewbot` merges under `R24` / PR `#18453`) [3][7].
* **Donate Button Precedent (`Inventory Setups` v1.26.0, 213,341 installs):** **Allowed, with strong precedent (`R07`, `R25`).** In `dillydill123/inventory-setups` (`InventorySetupsUpdateNewsPanel.java:27-136`, shipped in `runelite/plugin-hub#16922`), the sidebar displays a version-bump release card with three link-out buttons — **View Guide**, **Make a Suggestion**, and **Donate** (*"Want to make a donation? / Click here to buy me a coffee"*) — plus a hideable `?` header icon (`InventorySetupsPluginPanel.java:253-277`) [9][10]. Every button calls `LinkBrowser.browse(url)` (never `Desktop.browse`, which fails `R07`) and makes zero `OkHttpClient` calls (no `R15` IP warning required). The hard compliance boundary is **Rule R25** (`#19415`, `#19621`): **100% of plugin features must remain free** — zero paywalled presets, sync quotas, or supporter badges [3].
* **Highest-Leverage Feature Ideas Across All 51 Plugins:**
  1. **Active Shooting Stars card + `!stars` filter + Shortest Path button** in **Combat & Skilling Vitals** (lets the Board drop *Star Miners* from his sidebar).
  2. **Support / Release-Notes panel (`Guide` · `Suggest` · `Donate`)** in `runelite-plugin-dev` `template/modules/panel` for all 7 owned plugins.
  3. **`Inventory Setups` `PluginMessage` bridge (`inventory-setups` namespace)** in **Return Sets** & **Bank Views** (import/sync active setup without reflection; added in Inventory Setups v1.26.0 [9]).
  4. **Additional "Pre-Pot / Bank-Only" Items & Global Item Upgrade ("Replace Fire Cape → Infernal Cape across all setups")** in **Return Sets** & **Bank Views** (inspired by *Inventory Setups* [9]).
  5. **Pace-Tick Progress Bars, Daily/Weekly Reset Streaks & 30-Day Sparkline** in **Combat & Skilling Vitals** Goals (`task-0e75f0d0` enhancement, inspired by *Daily Goals* [11] & *Goal Planner* [12]).
  6. **Per-Item Bank Hover Notes & Merch/Keep Reasons** in **Bank Views** / **GIM Utilities** (inspired by *Bank Notes* [13], *Emote Clue Items* [14], and *Wasted Bank Space*).
  7. **Movable On-Canvas Sticky Checklist / Pin-Goal-to-Screen** in **Combat & Skilling Vitals** & **Quest Route** (inspired by *On-Screen Notes* [15] & *Daily Goals* [11]).
  8. **Attack-Option + Weapon-Category Lock & Wrong-Spellbook/Charge Guard** in **Build Guard** & **Return Sets** (inspired by *Inventory Setups* [9], *Spell Reminder* [16], and *Item Charges Improved* [17]).

---

## 2. Research Phase: Portfolio Map, Active Work & Guardrails

### 2.1 Our 7 Owned Plugins & Active StayPoint Tasks (Anti-Duplication Map)

Before ranking new ideas, we cross-checked every owned repository under `~/Documents/dev/runelite_plugins/10-plugins-owned/` and active RuneLite StayPoint tasks so no recommendation duplicates work already built or in flight:

| Owned Plugin | Repo & Token / Hub Status | Core Scope Today | Active / Related StayPoint Tasks (Do Not Re-Propose) |
|---|---|---|---|
| **GIM Utilities** | `group-ironman-plugin` (Hub PR `#20149`; near 200k token ceiling [3][18]) | Party-synced member cards, banks, group storage + diff log, `::find`, shared shopping lists, 7-webhook Discord embeds/digests | `task-1cab111b` / `task-05f5b876` (split <200k tokens + general Discord companion + Compare via Player Compare), `task-51ab0f29` (banked XP), `task-b2fd48ec` (lamp advice + member training goals), `task-5c580bdb` (storage/bank filters) |
| **Combat & Skilling Vitals** | `combat-vitals-plugin` (Live on Hub: `#15924`, `#20465`, `#20795` [3]) | Target & player HP readouts, accuracy, aggro timer, splashing, side pillars, skilling overhead badge, baskets/barrels, voice alerts, presets | `task-0e75f0d0` (goals better than Goal Tracker / XP Goalz + Max Hit calc), `task-5adcb817` (Bossing HP section, prayer/screen markers, farm run timers, spellbook presets), `task-cc241f11` (splashing + Remaining Casts), `task-62853f23` (GIM-style overlays, stacked level-ups, predicted hit, spec, NPC weaknesses) |
| **Quest Route** | `questpath-plugin` (Pre-Hub; bundled 218-quest graph) | Pure-safe quest & diary routing, one-trip shop run via `Shortest Path`, shopkeeper voice callouts, bank quest tab, GE buy-list, combat maths, locked gear | `task-51ab0f29` (banked XP), `task-5a0f8699` (lamp advice `+1` level gain), `task-f9ce8b0c` ("any tier" items), `task-ab56214f` (icon), `task-1f77b32a` (reachable sources) |
| **Player Compare** | `player-compare-plugin` | 2-player Hiscores diff table (skills by XP, bosses, activities across Normal/IM/HCIM/UIM/GIM) + throttled Friends/Clan leaderboards | `task-1cab111b` (receives GIM Compare integration) |
| **Bank Views** | `bank-views-plugin` | Read-only grouped bank views: Value tiers, Alch tiers (profit filter), Teleport jewellery, Combat & 17-skill Setups, Food/Potions, BIS, Bank Tag Layout export | `task-f5d30e1d` (sidebar with bank previews, Group Bank view, GIM storage, **emote clue items**), `task-68d0694d` (group settings & launch prep), `task-01960943` (bank title-bar collision avoidance) |
| **Return Sets** | `return-sets-plugin` | PvP/PvM loadout locking, F2P/Med presets, bank shortfall badges + ghost 28-slot icons, Withdraw-1 / Deposit-All swaps, dose/Barrows equivalence, GE set consolidation | `task-ccb9a6b9` ('Show Return Sets' filter fix, lock/deposit flow, nicer sidebar), `task-01960943` (bank button bar collisions) |
| **Build Guard** | `build-guard-plugin` | Restricted/pure build rules per skill (no XP, hard cap, soft cap, goal), red attack-style warning, party build-sharing ("at risk" alerts) | Planned quest-start warnings & lamp lockout wiring |

### 2.2 Code & Toolchain Touchpoints (`runelite-plugin-dev`)

* [`LESSONS.md`](../../LESSONS.md) (`#1`–`#15`): Enforces Filepath API (`R02`), `getResourceAsStream` (`R04`), `<200k` main-source tokens (`R05`), third-party HTTP warning + opt-in (`R15`), `PluginMessage` instead of reflection (`R06`), and headless `SwingDriver` UI tests.
* [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md): Master table of bot-blocking and reviewer-blocking rules (`R01`–`R26`).
* [`template/modules/BACKLOG.md`](../../template/modules/BACKLOG.md): Planned shared modules (`infobox`, `panel`, `hotkey`, `ui-testkit`, `shortest-path`, `login-gate`, `discord`, `voice`, `chat-command`, `notifier`).

### 2.3 Verified Assumptions & Threat / Risk Model

| # | Assumption Checked | Verification Method & Result |
|---|---|---|
| **A1** | *Star Calling Assist* (`star-calling-assist`) uses an unauthenticated GET endpoint. | **Refuted & refined (verified in source):** `SidePanel.java:382-405` in `zodaz/star-calling-assist` (`dd42ca20`) requires a non-empty `authorization` header on `GET https://public.starminers.site/crowdsource` (free Discord bot key via `/pluginkey`) [6]. Meanwhile, `https://map.starminers.site/Polygons.js:23` fetches an unauthenticated JSON feed at `https://map.starminers.site/data2` [8], **and** `Joonas8s/shooting-stars-commands` (`9b2fc0ad`) proves Hub reviewers approve third-party plugins calling `public.starminers.site/crowdsource` with a user-supplied `secret = true` key [7]. |
| **A2** | Adding an optional Star Miners feed forces an install-time `warning=` banner on our plugin's Hub page. | **Refuted (verified in `runelite/plugin-hub`):** `plugins/star-calling-assist` has `warning=` because crowdsourcing is its primary default-on function (`autoCall = true`) [6]. By contrast, `plugins/shooting-stars-commands` (`9b2fc0ad`) has **no `warning=` line** in its Hub manifest because `useStarMinersFeed` defaults to `false` and carries `@ConfigItem(warning = ...)` + a config check before `okHttpClient.newCall(...)` (`Rule R15`, confirmed on PR `#20018`) [3][7]. |
| **A3** | In-panel "Donate / Buy me a coffee" buttons pass Hub review if they only open a browser URL. | **Verified:** `InventorySetupsUpdateNewsPanel.java:101-118` (`16f2c0a3` / PR `#16922`) renders `JButton("Donate")` calling `LinkBrowser.browse("https://www.buymeacoffee.com/dillydill123")` alongside `View Guide` and `Make a Suggestion`, with zero paywalled features (`R07`, `R25`) [3][9][10]. |
| **A4** | Other Hub plugins' Java APIs (`@PluginDependency(GoalPlannerPlugin.class)`) can be injected directly on the Hub. | **Refuted (`Rule R18` / Packager):** Under `build=standard`, `plugin-hub-tooling` discards `build.gradle` and compiles solely against `net.runelite:client`, while `PluginClassLoader` isolates external plugin jars (`README.md:196`) [3]. Cross-Hub-plugin integration must use `EventBus` `PluginMessage` or `ConfigManager`, never `@PluginDependency` on external Hub classes. |

> **Risk & Threat Model (Network, Privacy, Token Budget & Bank Collisions):**
> 1. **IP Disclosure (`R15`):** Any background `OkHttpClient` call leaks the user's IP to a third-party operator. Mitigation: hard opt-in (`default false`), mandatory RuneLite warning string on the toggle, config check inside the HTTP client method immediately before `newCall`, `secret = true` on auth keys, and zero account/RSN transmission on read-only star fetches.
> 2. **200k-Token Reviewbot Ceiling (`R05`):** GIM Utilities already hit 204k tokens on PR `#20149` [3]. New standalone features (Active Stars, Rich Notes, Goals) **must not** be added to `group-ironman-plugin`; route them to **Combat & Skilling Vitals**, **Bank Views**, or **Return Sets** and move static lookup tables (e.g., 82 star coordinates) into `src/main/resources/` JSON/TSV loaded via `getResourceAsStream`.
> 3. **Bank Widget / Title-Bar Collisions (`R24`, `task-01960943`):** *Inventory Setups*, *Bank Tag Layouts*, *Banked Experience*, *Wasted Bank Space*, *Quest Route*, *Bank Views*, and *Return Sets* all compete for top-left bank buttons and `MenuEntryAdded` swaps. Mitigation: coordinate bank button x-offsets dynamically or expose views via the `Show worn items` right-click submenu / sidebar picker, and never rewrite server-action widgets (`setAction`).

---

## 3. Deep Dives: Star Miners API & Donate Button Precedent

### 3.1 Deep Dive 1 — Star Miners Public API & Sidebar-Free Integration

#### Does Star Miners expose a public API that `Star Calling Assist` uses?
**Yes.** `Star Calling Assist` (Hub slug `star-calling-assist`, published under `displayName=Star Miners` by Cute Rock / `zodaz`, **92,999 active installs**) is the official Star Miners crowdsourcing and viewer plugin [6]. Inspection of its Hub-pinned commit (`dd42ca20d1e0c97495b580439f9ac2b35dfbabd8`), the Star Miners web map (`map.starminers.site`), and the 2026 Hub-accepted `Shooting Stars Commands` plugin (`Joonas8s/shooting-stars-commands`, `9b2fc0ad4e9ee198ac3db425d5498d0789e4fe3f`) reveals **two live endpoints** serving the same underlying dataset [6][7][8]:

| Property | Endpoint A: Official Plugin API (`public.starminers.site`) | Endpoint B: Live Web Map Feed (`map.starminers.site`) |
|---|---|---|
| **URL** | `https://public.starminers.site/crowdsource` (`StarCallingAssistConfig.java:555` [6]; `StarService.java:32` [7]) | `https://map.starminers.site/data2` (`Polygons.js:23` [8]) |
| **Methods** | `GET` (fetch active stars) & `POST` (report/update/dead star) | `GET` only (`?timestamp=<epoch_ms>`) |
| **Authentication** | **`GET` requires `Authorization: <key>`** (`HTTP 401`/`403` if invalid/missing; `SidePanel.java:382`, `StarService.java:144`). Users get a free personal key in `discord.gg/starminers` (`#plugin-auth-keys`, `/pluginkey` bot command; `InfoPanel.java:65-68`). `POST` sends `authorization` header (empty string allowed for anonymous calls). | **Unauthenticated (`HTTP 200`)**, `Access-Control-Allow-Origin: *` (browser feed backing `map.starminers.site`). |
| **Required / Expected Headers** | `Authorization: <user_key>`, `Plugin: <Plugin Name>`, `User-Agent: <PluginName>/<ver> (+https://github.com/VinnyVanGogh/<repo>)` (required by Hub Rule `R15` [3]); `Star Calling Assist` also sends `crowdsourcing: true\|false` (`SidePanel.java:401-402` [6]). | Standard browser GET; **not** documented as a stable plugin contract (contrast `osrsportal.com`'s star endpoint, which was locked down to `401` when scraped [19]). |
| **Rate Limits & Polling Cadence** | `Star Calling Assist`: `@Schedule` every **30s**, hard client floor **`20s`** (`FETCH_TIMEOUT = 20_000` ms), **only** while sidebar is open & `GameState.LOGGED_IN` (`StarCallingAssistPlugin.java:256-264`, `SidePanel.java:108,374-395` [6]). `Shooting Stars Commands`: **45s cache + 45s cooldown** (`CACHE_DURATION_MILLIS = 45_000L`), single in-flight call lock, 64 KiB max response (`StarService.java:34-36` [7]). | Web map fetches on page load and manual/periodic refresh; community mirrors (`reldo.org`) poll at **60s** intervals [20]. |
| **Privacy Policy & Terms** | Published at [`https://public.starminers.site/privacypolicy`](https://public.starminers.site/privacypolicy): GDPR-compliant; collects **hashed IP address only** for **abuse prevention**; no third-party data sharing/selling; contact `https://discord.gg/starminers` [21]. | Same operator (Star Miners community, partnered with OSRSPortal; BuyMeACoffee-supported) [8]. |

#### Exact JSON Wire Schema (Verified Live & in Source)

* **`GET https://public.starminers.site/crowdsource` Response** (`SidePanel.java:441-463` [6], `StarService.java:199-277` [7], live `data2` sample [8]):
  ```json
  [
    {
      "world": 514,
      "location": 9,
      "calledBy": "anonymous",
      "calledLocation": "Varrock east bank",
      "calledAt": 1795068848.296,
      "minTime": null,
      "tier": 8,
      "maxTime": null
    }
  ]
  ```
  * **Depletion / Current-Tier Estimation Math** (`StarData.java:28-39` [6], `Polygons.js:345-359` [8]): Each tier lasts **7 minutes (`420,000 ms`)** while actively mined (`timeUntilDead[tier] = tier * 7 * 60 * 1000`). Elapsed minutes = `(nowEpochSec - calledAt) / 60.0`; estimated live tier = `max(1, reportedTier - floor(elapsedMinutes / 7))`, and estimated minutes remaining = `round(reportedTier * 7 - elapsedMinutes)`. Reports older than 90 minutes (`MAX_REPORT_AGE_SECONDS = 5400` in `StarService.java:37` [7]) or `tier < 1 || tier > 9` are discarded; deduplicate by keeping the highest `calledAt` per `world`.
  * **`location` Region Enum (`0`–`15`)** (`StarCallingAssistConfig.java:740-860` [6]): `0` Asgarnia, `1` Karamja/Crandor, `2` Feldip/Isle of Souls, `3` Fossil Island/Mos Le'Harmless, `4` Fremennik/Lunar, `5` Kourend, `6` Kandarin, `7` Kebos, `8` Desert, `9` Misthalin, `10` Morytania, `11` Piscatoris/Gnome, `12` Tirannwn, `13` Wilderness, `14` Varlamore, `15` Unknown/Varlamore ext.
* **`POST https://public.starminers.site/crowdsource` Payload** (`CallSender.java:20-55` [6] — **not needed for read-only viewing**):
  ```json
  { "sender": "", "world": 514, "tier": 8, "location": "Varrock east bank", "miners": -1 }
  ```

#### Compliance Verdict (`runelite-compliance`)

* **Feature Statement:** *"Allow the player to opt in to fetching active Shooting Star worlds, tiers, locations, and estimated depletion times from Star Miners' `public.starminers.site/crowdsource` API using their own Star Miners key, without keeping a separate Star Miners sidebar plugin installed."*
* **Rules Touched:**
  1. **Rule R15 (Third-Party Network Calls):** Requires opt-in boolean (`default false`), exact `@ConfigItem(warning = "This feature submits your IP address to a 3rd-party server not controlled or verified by RuneLite developers")`, config gate checked immediately before `okHttpClient.newCall(...)`, custom `User-Agent` pointing to our GitHub repo, `try (Response r = ...)` on `enqueue(...)`, and `secret = true` on the authorization key [3]. Because the toggle is off by default, **no Hub manifest `warning=` banner is required on the plugin** [3][7].
  2. **Rule R23 (Crowdsourcing Restrictions):** Forbids crowdsourcing *other players'* locations, gear, or names [4]. Shooting Stars are **world objects** (`GameObject`), not players. By implementing **read-only** star fetching (or omitting `Star Calling Assist`'s `countMiners()` `client.getPlayers()` scan), we never read or transmit data about other players.
  3. **Rule R24 & Automatic Review (`client.hopToWorld`):** `Star Calling Assist` calls `client.hopToWorld(world)` (`StarCallingAssistPlugin.java:336` [6]), which RuneLite maintainers warn **disqualifies a plugin from `reviewbot` automatic review** (`#18453` [3]), and calls `Desktop.getDesktop().browse(...)` (`InfoPanel.java:105` [6]), which is now **`bot-blocking` (`R07`)** [3]. Our implementation must **not** call `client.hopToWorld` or `Desktop.browse`; instead, highlight the player's current world, offer `LinkBrowser.browse("https://discord.gg/starminers")` for key setup, and offer one-click **Route via Shortest Path** (`PluginMessage("shortestpath", "path", ...)` using the 82 static star `WorldPoint`s from BSD-2-Clause `Star.java`, properly attributed in `THIRD_PARTY_NOTICES.md` per `R17`!).
* **Precedent:** **`Shooting Stars Commands`** (`Joonas8s/shooting-stars-commands` @ `9b2fc0ad`, accepted on Hub in 2026 under `build=standard` calling `https://public.starminers.site/crowdsource` with `useStarMinersFeed` + `authorizationKey`) [7], plus **`Star Calling Assist`** (`zodaz/star-calling-assist` @ `dd42ca20`, 92,999 installs) [6].
* **Verdict:** **`allowed, with precedent`** (use `https://public.starminers.site/crowdsource` + user `Authorization` key; do **not** scrape `map.starminers.site/data2` without Star Miners' explicit permission so our plugin's `User-Agent` is never blocked).

#### Which of Our Plugins It Fits Best

* **Winner: `Combat & Skilling Vitals` (`combat-vitals-plugin`)** — Specifically:
  1. **Collapsible "Shooting Stars" card** inside the **Skilling** sidebar tab (auto-filtering out PvP/High-Risk worlds, worlds above the player's total level, F2P vs Members, and stars above `Mining` level + boost, sorted by estimated tier & minutes left, with a one-click **Route** button to `Shortest Path` — directly solving `zodaz/star-calling-assist#27`, where users complained Shortest Path integration was broken/missing in Star Miners! [22]).
  2. **Local `!stars` / `::stars` lookup** (`!stars`, `!stars t7+`, `!stars varrock`) reusing the same 45s cache so the Board doesn't even have to open the Vitals sidebar tab while playing!
  3. **Live local-star enhancement on the Mining Skilling Badge:** When mining a crashed star locally (zero network needed), show current star layer %, XP/hr, stardust/hr, and time until layer/depletion right on Vitals' existing overhead Mining badge.
  * *Why not GIM Utilities as primary?* GIM Utilities is constrained by the **200k-token ceiling (`R05`)** (`task-1cab111b`). However, GIM Utilities *can* cheaply add a 15-line zero-HTTP `Party` event when a groupmate spots a high-tier star locally (`"Ember Fox found a T8 star on W514 (Varrock east bank)"`).

---

### 3.2 Deep Dive 2 — Donate Button Precedent (`Inventory Setups` v1.26.0)

#### Exact Implementation in `Inventory Setups` (`dillydill123/inventory-setups`)

We inspected `dillydill123/inventory-setups` at Hub commit `16f2c0a319672c2e19738276a17de63aea7216fa` (`version=v1.26.0`, merged via [`runelite/plugin-hub#16922`](https://github.com/runelite/plugin-hub/pull/16922)) [9][10]:

1. **Where it lives:**
   * [`src/main/java/inventorysetups/ui/InventorySetupsUpdateNewsPanel.java`](https://github.com/dillydill123/inventory-setups/blob/16f2c0a319672c2e19738276a17de63aea7216fa/src/main/java/inventorysetups/ui/InventorySetupsUpdateNewsPanel.java) (lines `27–136`)
   * [`src/main/java/inventorysetups/InventorySetupsPlugin.java`](https://github.com/dillydill123/inventory-setups/blob/16f2c0a319672c2e19738276a17de63aea7216fa/src/main/java/inventorysetups/InventorySetupsPlugin.java) (lines `343–344, 360–361`)
   * [`src/main/java/inventorysetups/ui/InventorySetupsPluginPanel.java`](https://github.com/dillydill123/inventory-setups/blob/16f2c0a319672c2e19738276a17de63aea7216fa/src/main/java/inventorysetups/ui/InventorySetupsPluginPanel.java) (lines `239, 253–277, 649, 713–741`)
2. **Exact Link Constants & UI Copy:**
   * `TUTORIAL_LINK = "https://github.com/dillydill123/inventory-setups#inventory-setups"` → `"Are you a new user? / For help and support, click here"` + `new JButton("View Guide")`
   * `SUGGESTION_LINK = "https://github.com/dillydill123/inventory-setups/issues"` → `"Have a suggestion? Found a bug? / Click here to create an issue"` + `new JButton("Make a Suggestion")`
   * `DONATION_LINK = "https://www.buymeacoffee.com/dillydill123"` → `"Want to make a donation? / Click here to buy me a coffee"` + `new JButton("Donate")`
3. **Exact Action Handler (Link-Out Only):**
   ```java
   final JButton linkToDonations = new JButton("Donate");
   linkToDonations.addActionListener(e ->
   {
       LinkBrowser.browse(DONATION_LINK);
   });
   ```
4. **Display Lifecycle (Non-Intrusive UX):**
   * On startup/redraw (`InventorySetupsPluginPanel.showCorrectPanel()`, lines `716–722`), the panel compares `plugin.getSavedVersionString()` (stored in `ConfigManager` under `inventorysetups.version`) against `plugin.getCurrentVersionString()` (loaded via `getResourceAsStream` from `/version_and_patch_notes/version.txt`).
   * Whenever a new plugin version ships (or on first install), `updateNewsPanelWrapper` replaces the body until the user clicks **`Return to Setups`** (`"Click here to hide this window / until the next update"`, lines `85–99`), which persists `savedVersionString = currentVersionString`.
   * During everyday use, a small `?` icon (`helpButton`, lines `253–277`) remains in the top-right title bar (`LinkBrowser.browse(TUTORIAL_LINK)`), hideable via `@ConfigItem(keyName = "hideHelpButton")` (`line 649`).
5. **Corroborating Hub Precedents:** Voluntary donation links (`Buy Me a Coffee`, `Patreon`, `PayPal`, `Ko-fi`) also appear across top Hub repos including `#1 Quest Helper` (Patreon + PayPal) [23], `#2 117 HD` (Patreon) [24], `#3 Sailing` & `#6 Tombs of Amascut` (Buy Me a Coffee) [25][26], `#4 Tile Packs` (Buy Me a Coffee) [27], and `#90 Emote Clue Items` (PayPal) [14].

#### Compliance Verdict (`runelite-compliance`)

* **Rules Touched:**
  * **Rule R07 (Process Execution / Browser):** `LinkBrowser.browse(String url)` is the **explicitly sanctioned** RuneLite utility (`Rejected-or-Rolled-Back-Features` wiki: *"`Desktop.browse` (`LinkBrowser.browse` is allowed)"*) [3][4]. Never use `Desktop.getDesktop().browse(...)` or `LinkBrowser.open(...)`.
  * **Rule R15 (Third-Party HTTP):** `LinkBrowser.browse(...)` hands the URL to the OS browser only on an explicit user click and makes **no network call from the RuneLite JVM**, so no `@ConfigItem(warning = ...)` or manifest `warning=` is needed.
  * **Rule R25 (No Paid / Paywalled Services — Hard Boundary):** Maintainers strictly reject any plugin that locks features, sync capacity, presets, or cosmetics behind donations or paid memberships (`runelite/plugin-hub#19415`: *"what part of 'we dont accept new plugins with paid services' was not clear to you"*; `#19621`: *"if you have any features locked behind a paywall the plugin will not be accepted"*) [3]. Copy must frame donating purely as optional appreciation (*"Buy me a coffee"* / *"Support development"*), never as unlocking anything.
* **Verdict:** **`allowed, with precedent`** (`dillydill123/inventory-setups` @ `16f2c0a3`, `runelite/plugin-hub#16922`).

#### Reusable Support Panel Blueprint for Our Template & 7 Plugins

Once the Board sets a donation URL (e.g., Buy Me a Coffee, Ko-fi, or GitHub Sponsors), we should add a tiny reusable `SupportBar` / `ReleaseNotesCard` helper to `runelite-plugin-dev/template/modules/panel`:
1. **Compact Support Strip (Footer or Collapsible "About & Support" Card in Sidebar):** Three flat RuneLite-styled buttons — **`Guide`** (`README.md` / `SETUP.md`), **`Suggest / Bug`** (`/issues/new`), and **`Donate`** (hidden or omitted until `donationUrl` is non-empty) — all invoking `LinkBrowser.browse(...)`, plus a `@ConfigItem(keyName = "hideSupportLinks")` toggle (default `false`).
2. **Optional One-Time "What's New" Card on Version Bump:** Reads `/version.txt` + `/patch_notes.txt` via `getResourceAsStream` (`R04`), compares against `ConfigManager.getConfiguration(group, "seenVersion")`, and dismisses in one click (`Got it`), matching *Inventory Setups* v1.26.0.

---

## 4. Detailed Scan — The 11 Board-Named Plugins

Every plugin below was inspected at its exact live `runelite/plugin-hub` commit (`2026-11-18`).

### 4.1 On-Screen Notes (`on-screen-notes`)
* **Hub Stats & Repo:** **2,341 installs** · [`raiyni/example-plugin`](https://github.com/raiyni/example-plugin/tree/afb6f4e1aef63d089317daa8872bb27dc8267637) @ `afb6f4e1` · Author: `raiyni` (Ron Young) [1][15]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2024, Ron Young`) — permissive; attribution required if lifting code (`R17`) [15].
* **What It Does:** Renders movable, individually toggleable sticky-note `OverlayPanel`s directly onto the game canvas. Managed via `::notes add|list|edit|toggle|delete` chat commands, Shift+Right-Click `Walk here` menu entries, or Alt/Right-Click `OverlayMenuClicked` (`Edit Note`, `Hide Note`, `Delete Note`), with per-note title/body/background colors via `RuneliteColorPicker` and `ChatboxPanelManager` text prompts (`<b>` for newlines) [15].
* **What Players Love (Hub / Code / Usage):** Keeping a short reminder ("Bring spade + rope", "Switch to Thralls", "Don't click Defensive", "Farm run order") visible **on the canvas** while playing so they can close the 225px RuneLite sidebar and save horizontal screen space. Pain point: editing multi-line text via the single-line OSRS chatbox (`<lt>b<gt>` tags) is clunky.
* **Which of OUR Plugins It Fits:**
  * **Combat & Skilling Vitals** (`task-5adcb817` already touches screen markers; adding a "Pin reminder note / active goal to canvas" overlay with sidebar editing solves On-Screen Notes' clunky chatbox input!).
  * **Quest Route** & **GIM Utilities** ("Pin current shopping list / custom note as a compact movable HUD card").
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Pin-to-Canvas Sticky Note / Checklist Card** edited from sidebar Swing `JTextArea` (not chatbox `<b>` tags) with `OverlayMenuClicked` *Hide / Check off* (**High Value / Low Effort** — fits **Combat & Skilling Vitals** or **GIM Utilities**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R22` (Boss & Combat Restrictions — *"No additional visual or audio indicators of a boss mechanic, unless it is a manually triggered external helper"*) & `R24` (Menu Restrictions — only `MenuAction.RUNELITE` / `OverlayMenuClicked`).
  * *Precedent:* `on-screen-notes` (`afb6f4e1`) + base client `Screen Markers`. Static user-authored text overlays that do not react to boss animations/ticks are **Verdict: `allowed, with precedent`**.

### 4.2 Rich Text Notes (`rich-text-notes`)
* **Hub Stats & Repo:** **6,678 installs** · [`lgwood/rich-text-notes`](https://github.com/lgwood/rich-text-notes/tree/9d547d95e89eca151d741e14fcd7960f349610a7) @ `9d547d95` · Author: `Seafoo` (Lucas Wood) · `build=standard` [1][28]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2025, Lucas Wood`; note its own `LICENSE` omits the `All rights reserved.` line — our repos keep the exact Hub template per `R17`) [28].
* **What It Does:** Replaces RuneLite's plain-text `Notes` panel with multi-note tabs, multiple split editor panes, font sizing, bold/italic/strikethrough (`Ctrl+B/I`, `Ctrl+Shift+S`), undo/redo (`Ctrl+Z/Y`), note tags, **inline OSRS item icon "emoji"**, local persistence, and **per-note RuneLite Cloud Profile Sync** (up to 20 notes × 8 KB stored in `ConfigManager` profile keys, with automatic `(conflict)` copy creation on two-machine sync collisions) [28].
* **What Players Love (README / Issues):** Multiple named/tagged notes instead of one giant scratchpad, inline OSRS item icons, and cloud sync across desktop/laptop without a third-party account. Issue `#14` requests configurable horizontal wrapping/scrollbars on narrow/HiDPI setups [29].
* **Which of OUR Plugins It Fits:**
  * **GIM Utilities** (shared **Group Notes / Pinboard** tab synced over RuneLite Party with item icon shortcodes, e.g., `[Dragon warhammer]`, though mind the 200k token cap — keep lightweight or wait until after `task-1cab111b` split!).
  * **Return Sets** & **Bank Views** (per-setup rich notes with inline item icons).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Conflict-Safe RuneLite Profile Cloud Sync + Checksum Versioning** for small user configs/presets (<8 KB per entry) across **Return Sets** & **Bank Views** (**High Value / Low Effort**).
  2. **Per-Setup Notes Field with Search (`notes:<query>`)** in **Return Sets** & **Bank Views** (**Medium Value / Low Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R02` (Filepath API — note `rich-text-notes` README mentions `.runelite/rich-text-notes` and *"Show Notes Directory"*; for any new/updated plugin, disk files **must** use `getPluginDirectory()` `Filepath` API, and **never** call `Desktop.open` / `LinkBrowser.open` to open a folder per `R07`!).
  * *Verdict:* **`allowed, with precedent`** when using `Filepath` + `ConfigManager` profile keys (print folder path as selectable text instead of opening OS Finder/Explorer).

### 4.3 Bank Notes (`zom-bank-note-plugin`)
* **Hub Stats & Repo:** **860 installs** · [`JZomDev/zom-external-plugins`](https://github.com/JZomDev/zom-external-plugins/tree/96241cfe2c654711629a2c934afe83621b1ded65) @ `96241cfe` · Author: `zom` [1][13]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2023, Zom`) [13].
* **What It Does:** Hooks `MenuEntryAdded` when `groupId == InterfaceID.BANK && option.equals("Examine")`, appends a `MenuAction.RUNELITE` `"Edit Item Notes"` entry (`BankNotesPlugin.java:78-95`), prompts via `chatboxPanelManager.openTextInput(itemName + ": ")`, saves `{itemId -> note}` JSON in `ConfigManager`, and draws a hover tooltip overlay (`BankItemNotesOverlay`) whenever hovering that item in the bank [13].
* **What Players Love:** Zero-sidebar-clutter item annotations directly inside the bank ("Bought @ 14.2M", "Keep for Master Falo step", "Ember Fox's loan — return after slayer task").
* **Which of OUR Plugins It Fits:**
  * **Bank Views** (natural home! Annotate why an item is kept, buy price, or custom tag note; also surfaces in Bank Views' Alch/Value views so you don't alch/sell annotated items).
  * **GIM Utilities** ("Loaned / Reserved" tag on an item in Group Storage or member bank so teammates see `"Reserved for Mithril gloves"` on hover!).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Right-Click `"Set Item Note"` in Bank + Hover Tooltip + "Annotated Items" Filter** in **Bank Views** (**High Value / Low Effort** — ~80 lines of code!).
  2. **Group Storage Item Note / Reservation Badge** in **GIM Utilities** (post-token-split; **Medium Value / Low Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R24` (Menu Restrictions — adding menu entries) & `R14` (`WidgetInfo`/`WidgetID` deprecation).
  * *Precedent:* `zom-bank-note-plugin` (`96241cfe`) + base client `Bank Tags`. Adding a `MenuAction.RUNELITE` client-only entry on `Examine` sends zero server packets; use `net.runelite.api.gameval.InterfaceID` instead of legacy `WidgetUtil`/`InterfaceID` constants (`R14`). **Verdict: `allowed, with precedent`**.

### 4.4 Resource Tracker (`resourcetracker`)
* **Hub Stats & Repo:** **1,609 installs** · [`Ludwilton/resourcetracker`](https://github.com/Ludwilton/resourcetracker/tree/5a9d7e6c6ea058a7d271f0e6f0e9cb50c3781be7) @ `5a9d7e6c` · Author: `Ludwilton` (Ludwig Carlegrund) · `build=standard` [1][30]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2025, Ludwig Carlegrund`) [30].
* **What It Does:** Sidebar tracker for item quantity goals (`1000`, `25k`, `1.5m` shorthand) grouped into drag-reorderable custom categories, summing across **toggleable containers** (Bank, Inventory, Seed Vault, Potion Storage, Item Retrieval Service, Group Storage, Sailing Boats), with per-category or per-item **"Track Inventory Only"** mode (header turns orange for single-trip gathering) and clipboard JSON import/export [30].
* **What Players Love:** Multi-container awareness (especially **Potion Storage**, **Seed Vault**, **Group Storage**, and **Sailing cargo holds**!) plus the one-click **"Inventory-Only" toggle** when doing a single gathering trip vs banking toward a 10k-item grind.
* **Which of OUR Plugins It Fits:**
  * **GIM Utilities** (Shopping Lists already do *need / have / get* across banks + group storage + inventory + equipment; adding **Seed Vault & Potion Storage** container caching + clipboard JSON import/export makes GIM Shopping strictly better).
  * **Combat & Skilling Vitals** (Goals in `task-0e75f0d0`: item-gathering sub-goals with **Inventory-Only vs All-Containers** toggle).
  * **Quest Route** (counting **Seed Vault** and **Potion Storage** toward quest/diary item requirements!).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Seed Vault + Potion Storage Container Snapshots** in **Quest Route**, **Bank Views**, **Return Sets**, and **GIM Utilities** (**High Value / Low-Medium Effort**).
  2. **`k` / `m` Shorthand Quantity Parser (`25k`, `1.5m`)** across all goal/threshold inputs in our `stats`/`panel` template (**Medium Value / Trivial Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R06` (Reflection — note `docs/runelite/hub-rules.md` `#40` records that `runelite/plugin-hub#19918` for *Resource Tracker* was originally flagged by the bot for reflection before removing it! [3]) & `R20` (`RSProfile` scoping so container caches don't bleed across alts).
  * *Verdict:* **`allowed, with precedent`** (`5a9d7e6c`), strictly reading containers via `ItemContainerChanged` + varbits (never reflection).

### 4.5 Goal Planner (`goalplanner`)
* **Hub Stats & Repo:** **665 installs** · [`AKAddons/runelite-goal-planner`](https://github.com/AKAddons/runelite-goal-planner/tree/8e1e489d25455da54a1d32e1fbf43e100e6c6b09) @ `8e1e489d` · Author: `ajkatz` (`AKAddons`) [1][12]
* **Licence:** **BSD-2-Clause** (`Copyright (c) AKAddons`) [12].
* **What It Does:** Full-featured sidebar planner with **8 auto-tracked goal types** (Skill XP/level, Quest, Achievement Diary, all 640 Combat Achievements via `CA_TASK_COMPLETED_0..19` varps, 89 Boss KCs, Item/Resource grinds with set fan-out, 16 Account Metrics including decaying Miscellania approval & Slayer points, and Custom), **in-game right-click "Add Goal"** directly on Skills/Quest/Diary/Collection Log/CA widgets, **automatic prerequisite tree seeding**, **⚠ Blocked-by-prerequisites badge** (click to add missing prereqs), **file-tree dependency nesting**, **Repeatable slices** (e.g., right-click *99 Woodcutting* → *300k XP/day*; right-click *Bandos chestplate* → *20 Graardor kills/week*), full **`⌘Z / ⌘⇧Z` undo/redo**, multi-select bulk actions, and compact **`GPSHARE…` share codes** + Saved Plans library [12][31].
* **What Players Love:** Zero manual check-offs (everything auto-tracks from game state), right-clicking directly inside the Stats/Diary/Collection Log tabs to add a goal in 2 seconds, decaying Miscellania 100% approval auto-reopening, and turning a daunting 99/drop grind into a daily/weekly repeatable slice.
* **Which of OUR Plugins It Fits:**
  * **Combat & Skilling Vitals** (`task-0e75f0d0` is building Goals right now! Goal Planner's **in-game Stats-tab right-click "Set Vitals Goal"**, **repeatable daily XP/KC slices**, and **decaying Miscellania / account metric goals** are prime differentiators).
  * **Quest Route** & **Build Guard** (the **⚠ Blocked-by-prerequisites / Blocked-by-build-cap** inline badge pattern and `⌘Z` undo stack).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Right-Click Skill in Stats Tab → "Set Goal"** (`MenuAction.RUNELITE` on skill widgets) in **Combat & Skilling Vitals** (**High Value / Low Effort**).
  2. **Long-Grind → Daily Slice Helper** ("99 Mining → 150k XP/day = 24 days") in **Combat & Skilling Vitals** (**High Value / Low-Medium Effort**).
  3. **Compact Share Codes (Definitions Only, Never Personal Progress)** for plans/presets (**Medium Value / Medium Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R24` (Menu Restrictions — only `MenuAction.RUNELITE` entries on Stats/Quest/Diary widgets, never triggering server actions), `R26` (`authors=ajkatz` required in Hub manifest because `AKAddons` is a GitHub Org [3]), and **`R18` Trap in `API.md`:** Goal Planner's `API.md` suggests `@PluginDependency(GoalPlannerPlugin.class)` [31], which **fails Hub `build=standard` packaging** for external plugins; cross-plugin integration must use `PluginMessage`.
  * *Verdict:* Core features **`allowed, with precedent`** (`8e1e489d`); skip `@PluginDependency` in favor of `PluginMessage`.

### 4.6 Daily Goals (`daily-goals`)
* **Hub Stats & Repo:** **54 installs** (newly published in 2026!) · [`Ing-en/daily-goals`](https://github.com/Ing-en/daily-goals/tree/ac54e28be822e9f37eaadecaf7ad808122de022b) @ `ac54e28b` · Author: `Ing-en` · `build=standard` [1][11]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2026, Ing-en`) [11].
* **What It Does:** Dedicated daily & weekly habit/goal tracker for Skills (XP gain or target level), Bosses, Raids, Minigames (GotR rifts, Sepulchre floors), Clue scrolls, and custom KC chat strings. Features **custom reset clock** (`HH:MM`, local or `00:00 UTC`), **weekday-only schedules** (skipping off-days without breaking streaks!), **weekend multiplier** (e.g., 150% on Sat/Sun), **carry-over modes** (none, extra progress, missed deficit, or both), **even-pace tick mark on progress bar** (turns amber when behind pace for the day!), **30-day / 30-week hoverable history bar chart**, **Copy goals from another character** menu (`RSProfile` aware), XP-Tracker-style 2-line overlay, and **"Green-fill" infobox** [11].
* **What Players Love:** Despite being brand new (54 installs), its design solves every complaint players have with *XP Goalz*: readable UI (no cryptic regex schedule syntax!), amber behind-pace indicator, streak preservation on scheduled rest days, one-click alt-character goal copying, and 30-day bar charts.
* **Which of OUR Plugins It Fits:**
  * **Combat & Skilling Vitals** (`task-0e75f0d0` — directly informs how to make Vitals' Goals strictly better than *Goal Tracker* and *XP Goalz*!).
  * **Player Compare** / **GIM Utilities** (weekly XP/KC pace & streak concepts).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Even-Pace Tick Mark + Amber "Behind Pace" Bar + Streak Counter (Rest-Day Safe)** in **Combat & Skilling Vitals** Goals (**High Value / Low Effort**).
  2. **"Copy Goals From Alt Character" (`RSProfile` picker)** in **Combat & Skilling Vitals** & **Build Guard** (**Medium-High Value / Low Effort**).
  3. **30-Day Mini Sparkline / Bar Chart** on goal cards + **Carry-Over Surplus/Deficit option** (**Medium Value / Low-Medium Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R20` (`RSProfile` per-character storage in `ConfigManager`) & `R21` (immutable `GoalView` snapshots passed from `GameTick` on client thread to Swing panel [11] — textbook compliance!).
  * *Verdict:* **`allowed, with precedent`** (`ac54e28b`).

### 4.7 Goal Tracker (`goal-tracker`)
* **Hub Stats & Repo:** **3,649 installs** · [`Darkforge317/rl-goal-tracker`](https://github.com/Darkforge317/rl-goal-tracker/tree/cd1320f0aef7398fd87b3ae974726fd5a5306dd2) @ `cd1320f0` · Authors: `Darkforge317`, `Toofifty`, `cecilia-sanare`, `AhDoozy` · `build=standard` [1][32]
* **Licence:** **BSD-2-Clause** (Note: `LICENSE` file still says `Copyright (c) 2019, dillydill123` from a copied template; if borrowing any code, credit both `dillydill123` and `Toofifty`/`Darkforge317` per `R17`, though clean-room implementation is preferable) [32].
* **What It Does:** Checklist-oriented goal cards with visual progress bars, pinning favorite goals to top of Home panel, **built-in progression presets** (*Barrows gear*, *Void armor*, *Ironman progression*), automatic quest prerequisite expansion, item search, and JSON import/export [32].
* **What Players Love (README / Reddit):** **Built-in Ironman & mid-game gear presets** so new/returning players don't start from an empty panel ("Add from preset → Void / Barrows / Ironman"), plus pinning active goals. Pain point on Reddit: periods of upstream maintenance inactivity between forks (`Toofifty` → `Darkforge317`) and lack of in-game HUD/pace integration [32][33].
* **Which of OUR Plugins It Fits:**
  * **Combat & Skilling Vitals** (`task-0e75f0d0` explicitly targets beating *Goal Tracker*!).
  * **GIM Utilities** (Shopping tab already has **1 Def Pure** build presets; adding *Barrows / Void / Early Iron / Moons of Peril / Royal Titans* presets extends that exact strength!).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Starter Goal / Shopping Presets** (*Early Ironman*, *Void*, *RFD Barrow/Mithril Gloves*, *Song of the Elves Prereqs*) in **Combat & Skilling Vitals** & **GIM Utilities** (**High Value / Low Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R02` (JSON import/export must use clipboard or `Filepath.Chooser`, never `JFileChooser` / `java.io.File`) & `R17` (accurate copyright holders in `LICENSE`).
  * *Verdict:* **`allowed, with precedent`** (`cd1320f0`).

### 4.8 XP Goalz (`xp-goalz`)
* **Hub Stats & Repo:** **4,434 installs** · [`hybridbrizz/Xp-Goals`](https://github.com/hybridbrizz/Xp-Goals/tree/e9f644c346eab3ce3a038337ac8ccbee5502f1bf) @ `e9f644c3` · Author: `hybridbrizz` (Eric Versteeg) [1][34]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2023, Eric Versteeg`) [34].
* **What It Does:** Tracks per-skill XP targets on recurring hourly, daily, weekly, monthly, or yearly resets, with hover history of recent periods and a custom DSL (`[Mon]->[3pm-5pm]=20000`, `[M]->[D|~2|3]`) for arbitrary time-window XP schedules [34].
* **What Players Love & Hate:** Players love **hourly / session XP micro-goals** ("50k Agility XP before dinner") and seeing recent period results on mouseover; players dislike the steep `[Y]->[M]->[W]->[D]->[H]` text-DSL required for custom schedules.
* **Which of OUR Plugins It Fits:**
  * **Combat & Skilling Vitals** (`task-0e75f0d0` explicitly targets beating *XP Goalz*! Replacing XP Goalz's text DSL with clean UI presets — *Session / 1 Hour / Today / This Week* — plus Vitals' live overhead badge & voice completion chime completely obsoletes it).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **1-Click "1-Hour / Session XP Micro-Goal" Mode** wired into Vitals' overhead skilling badge & voice completion line (**High Value / Low Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R08` / `R21` (local `StatChanged` + `LoginGate` baseline `LESSONS.md #8` so login XP sync never counts as gained goal XP!).
  * *Verdict:* **`allowed, with precedent`** (`e9f644c3`).

### 4.9 Inventory Setups (`inventory-setups` — Also Rank #23 Overall)
* **Hub Stats & Repo:** **213,341 installs (#23 overall)** · [`dillydill123/inventory-setups`](https://github.com/dillydill123/inventory-setups/tree/16f2c0a319672c2e19738276a17de63aea7216fa) @ `16f2c0a3` (v1.26.0+) · Author: `dillydill123` · `build=standard` [1][9]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2019, dillydill123`) [9].
* **What It Does:** Industry-standard gear & inventory setup manager: saves 28-slot inventory, 14-slot equipment, **Rune Pouch**, **Bolt Pouch**, **Dizana's Quiver**, **Spellbook**, **Attack Option** (`Chop`/`Slash`/`Block`), **Additional Filtered Items** (pre-pot items shown in bank filter without occupying the setup), and **Notes**; integrates directly with core `BankTagsPlugin` `LayoutManager` (Preset & ZigZag auto-layouts, potion storage support); highlights mismatched slots (exact, fuzzy variants, unordered, stack `</>/!=`); switches setups via right-clicking the bank's **"Show worn items"** button (with Section submenus); supports Standard / Compact / Icon views, sections, favorites, `item:` and `notes:` search prefixes, mass import/export, **Shift+Right-Click "Update item across ALL setups"**, UIM ground-item menu prioritization, the v1.26.0 **Support / Update News panel** (Section 3.2), and the v1.26.0 **`inventory-setups` `PluginMessage` API** (`setups-changed`, `active-setup-changed`, `get-setups`, `get-active-setup-contents`, `view`, `clear`) [9].
* **What Players Love (README / Issues):** Fuzzy item matching (charges, doses, Barrows degradation, God capes), auto Bank Tag Layouts with ZigZag ordering, Additional Filtered Items for pre-potting, global item upgrade across all setups, and right-clicking *Show worn items* inside the bank. Issues highlight profile-sync data-loss fears (`#116` — making easy backup/export critical) and wanting *Show worn items* setup selection to auto-activate filtering without opening the sidebar (`#427`) [35][36].
* **Which of OUR Plugins It Fits:**
  * **Return Sets** (massive fit: `inventory-setups` `PluginMessage` import/sync, **Dizana's Quiver + Bolt Pouch** tracking alongside Rune Pouch, **Additional Pre-Pot Items**, **Saved Attack Option**, and **Global Upgrade Item Across Setups**).
  * **Bank Views** (`Show worn items` right-click menu integration to avoid bank title-bar collisions in `task-01960943`; Compact/Icon view modes; `item:` search prefix; Support/Donate panel).
  * **Build Guard** (verifying saved **Attack Option** against pure build caps when equipping a setup!).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Support / Release-Notes Panel (`View Guide` · `Make a Suggestion` · `Donate`)** via `LinkBrowser.browse` across all 7 plugins (**High Value / Low Effort** — Section 3.2).
  2. **`PluginMessage("inventory-setups", "get-setups" / "get-active-setup-contents")` Bridge** in **Return Sets** & **Bank Views** so players' existing Inventory Setups work seamlessly with Return Sets' GE re-buying! (**High Value / Low-Medium Effort**).
  3. **Additional Bank-Only (Pre-Pot) Items + Quiver/Bolt Pouch Tracking** in **Return Sets** (**High Value / Medium Effort**).
  4. **Right-Click Bank `"Show worn items"` Submenu** as a collision-free bank view/preset switcher (`task-01960943`) (**High Value / Low Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R06` (`PluginMessage` namespace `inventory-setups` is 100% sanctioned — zero reflection!), `R02` (Note: Inventory Setups still has legacy `JFileChooser` / `java.nio.file` grandfathered in `InventorySetupsPlugin.java:237,314`; **our** plugins must use `Filepath` / `Filepath.Chooser` per `R02`), `R07` & `R25` (Donate link-out via `LinkBrowser.browse`, zero paywalls).
  * *Verdict:* **`allowed, with precedent`** (`16f2c0a3`).

### 4.10 Star Calling Assist / Star Miners (`star-calling-assist`)
* **Hub Stats & Repo:** **92,999 installs (#63 overall)** · [`zodaz/star-calling-assist`](https://github.com/zodaz/star-calling-assist/tree/dd42ca20d1e0c97495b580439f9ac2b35dfbabd8) @ `dd42ca20` (`displayName=Star Miners`) · Author: `Cute Rock` (`zodaz`) [1][6]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2022, zodaz`; credits `pwatts6060/star-info` for miner-area bounds) [6].
* **What It Does:** Crowdsources crashed Shooting Stars (`GameObjectSpawned` / `Despawned`) via auto-call or minimap horn button (`POST https://public.starminers.site/crowdsource`) and displays a sortable sidebar table (`World`, `Tier`, `Location`, `Dead` ETA, `Found by`) polled every 30s (`GET https://public.starminers.site/crowdsource` with Discord `Authorization` key), with region toggles (`0–15`), F2P/Members/PvP/High-Risk/Total-Level filters, and double-click world hopping [6].
* **What Players Love (README / Issues / PRs):** Having a live, sortable in-client list of high-tier AFK stars filtered by region and total level without alt-tabbing to Discord. Top complaints in GitHub issues/PRs: **broken/missing Shortest Path integration** (`#27` — users want right-click → *Navigate with Shortest Path* [22]), disappearing minimap call horn (`#26` [37]), and wanting a quick **`!stars` chat command** (`PR #30` / `shooting-stars-commands` [7][38]) so they don't have to keep the Star Miners panel open!
* **Which of OUR Plugins It Fits:** **Combat & Skilling Vitals** (primary — Skilling tab + `!stars` command + Shortest Path routing; see full spec in Section 3.1) + optional local Party callout in **GIM Utilities**.
* **Ranked Features Worth Building (Value vs Effort):**
  1. **Opt-In Star Miners Active Stars Card + `!stars` Chat Filter + Shortest Path Button** in **Combat & Skilling Vitals** (**Very High Value / Low-Medium Effort** — Section 3.1).
* **Hub-Rule Notes (`runelite-compliance`):** Full compliance analysis in **Section 3.1** (`R15` opt-in + warning + repo `User-Agent`, `R23` no player scanning, `R24` omit `client.hopToWorld` to preserve `reviewbot` eligibility, `R07` `LinkBrowser.browse` instead of `Desktop.browse`). **Verdict: `allowed, with precedent`** (`Joonas8s/shooting-stars-commands` @ `9b2fc0ad` [7]).

### 4.11 Emote Clue Items (`emote-clue-items`)
* **Hub Stats & Repo:** **67,326 installs (#90 overall)** · [`larsvansoest/emote-clue-items`](https://github.com/larsvansoest/emote-clue-items/tree/2ab1220cbccba512c2f6744b217c266524e70be9) @ `2ab1220c` · Author: `Lars van Soest` [1][14]
* **Licence:** **BSD-2-Clause** (`Copyright (c) 2021, Lars van Soest`) [14].
* **What It Does:** Highlights every item required for Beginner–Master emote clue steps across bank, inventory, equipment, shops, and interfaces using clue-tier color ribbons; tracks **STASH unit build & fill status** per `RSProfile` (including **Watson's house noticeboard sync** in v4.2.0); marks STASH locations on the world map; and provides a searchable/filterable sidebar checklist [14].
* **What Players Love (README / Issues):** **"Take back your bank space"** — knowing instantly while cleaning the bank whether an obscure item (e.g., *Mitre*, *Splitbark*, *Rune heraldic helm*) is needed for an unfilled STASH unit vs safe to alch/drop! Issues highlight missing item variants (`#139` Scroll-of-imbuing Slayer helmet (i)), Falo-the-Bard Master items (`#5` *Tzhaar-ket-om*), new Varlamore STASHes (`#115` Twilight Temple), and wanting a chat alert when a newly obtained Collection Log item also completes a clue requirement (`#34`) [39].
* **Which of OUR Plugins It Fits:**
  * **Bank Views** (**Already in flight on `task-f5d30e1d`!** Make sure Bank Views covers **Falo the Bard + Charlie the Tramp + Varlamore STASHes + imbued/variant IDs**, and integrates with Alch/Value views via a *"Hide items needed for unfilled STASHes"* safety toggle so players never alch a clue item!).
  * **GIM Utilities** ("Who in the group owns the Master/Elite emote item we need right now?" — tradeable emote items are famously shared across GIM teams!).
* **Ranked Features Worth Building (Value vs Effort):**
  1. **"Protect Unfilled Clue / Falo Items" Filter in Alch Tiers** + Variant/Varlamore STASH coverage in **Bank Views** (extends `task-f5d30e1d`; **High Value / Low Effort**).
  2. **Group Clue-Item Lookup Preset** in **GIM Utilities** Shopping / Find (**Medium-High Value / Low Effort**).
* **Hub-Rule Notes (`runelite-compliance`):**
  * *Rule near:* `R20` (`RSProfile` per-character STASH config keys), `R21` (`WidgetItemOverlay` caching — never recompute STASH maps per frame in `renderItemOverlay`!).
  * *Verdict:* **`allowed, with precedent`** (`2ab1220c`).


---

## 5. Top 41 Plugin Hub Plugins by Active Installs (`runelite-1.13.7`)

Because `#23 Inventory Setups` (`213,341` installs) overlaps the 11 named plugins above, scanning **Ranks `#1` through `#41`** covers **40 additional distinct top-installed Hub plugins** (`51` unique plugins total). Install counts are exact live figures from `https://api.runelite.net/runelite-1.13.7/pluginhub` on `2026-11-18` [2].

### 5.1 Master Overview Table (Ranks #1–#41)

| Rank | Slug | Display Name | Installs | Licence | Primary Portfolio Fit | Compliance Verdict for Reusable Ideas |
|---:|---|---|---:|---|---|---|
| 1 | `quest-helper` | Quest Helper | 542,800 | BSD-2-Clause | Quest Route, Build Guard | `allowed, with precedent` (via `PluginMessage` only; `#2756`) |
| 2 | `117hd` | 117 HD | 369,984 | BSD-2-Clause (+ asset notice) | Template (Donate/Support UX) | Out of scope (GPU shaders); Support links `allowed` |
| 3 | `sailing` | Sailing | 364,566 | BSD-2-Clause | Combat & Skilling Vitals, Quest Route | `allowed, with precedent` (skilling overlays & mute modes) |
| 4 | `tile-packs` | Tile Packs | 350,843 | BSD-2-Clause | Combat & Skilling Vitals, Quest Route | `restricted` (manual/curated packs OK; no auto boss stand-tiles `R22`) |
| 5 | `guardians-of-the-rift-helper` | Guardians of the Rift Helper | 328,211 | BSD-2-Clause | Combat & Skilling Vitals | `allowed, with precedent` (skilling minigame timers/alerts) |
| 6 | `tombs-of-amascut` | Tombs of Amascut | 309,063 | BSD-2-Clause | Template (`ReleaseNotes`), Return Sets | **Raid boss mechanics `forbidden` (`R22`)**; QoL UI patterns `allowed` |
| 7 | `wikisync` | WikiSync | 298,148 | BSD-2-Clause | Quest Route, Player Compare | `allowed, with precedent` (`R15` warning if syncing externally) |
| 8 | `better-npc-highlight` | Better NPC Highlight | 290,808 | BSD-2-Clause | Combat & Skilling Vitals, Quest Route | `allowed, with precedent` (non-boss/non-PvP-level highlights `R22`/`R23`) |
| 9 | `the-gauntlet` | The Gauntlet | 269,295 | BSD-2-Clause | Combat & Skilling Vitals | **New boss combat helpers `forbidden` (`R22`)**; prep resource counters `allowed` |
| 10 | `zulrah-helper` | Zulrah Plugin | 260,167 | BSD-2-Clause | Compliance benchmark (`R22`) | `restricted` (manual-input panel only; zero game-state reading `R22`) |
| 11 | `mahogany-homes` | Mahogany Homes | 247,867 | BSD-2-Clause | Combat & Skilling Vitals, Quest Route | `allowed, with precedent` (contract session stats + `Shortest Path`) |
| 12 | `tempoross` | Tempoross | 239,165 | BSD-2-Clause | Combat & Skilling Vitals | `allowed, with precedent` (skilling boss timers & pie/tick modes) |
| 13 | `party-panel` | Hub Party Panel | 238,998 | BSD-2-Clause | GIM Utilities, Build Guard | `allowed, with precedent` (**never auto-join party** `R24` / `#19833`) |
| 14 | `easy-giantsfoundry` | Easy Giants' Foundry | 231,869 | BSD-2-Clause (`dillydill123` header) | Combat & Skilling Vitals | `allowed, with precedent` (skilling heat/stage color semantics) |
| 15 | `banked-experience` | Banked Experience | 227,375 | BSD-2-Clause | GIM Utilities, Quest Route (`task-51ab0f29`), Bank Views | `allowed, with precedent` |
| 16 | `mastering-mixology` | Mastering Mixology | 225,692 | BSD-2-Clause | Combat & Skilling Vitals, Bank Views | `allowed, with precedent` (herblore reward goals & potion IDs) |
| 17 | `rogues-den` | Rogues' Den | 224,984 | BSD-2-Clause | Quest Route (Void/Rogue outfit routing) | `allowed, with precedent` (static skilling obstacle markers) |
| 18 | `bank-tag-layouts` | Bank Tag Layouts | 222,761 | BSD-2-Clause | Bank Views, Return Sets | `allowed, with precedent` (prefer core `BankTagsPlugin` `LayoutManager`!) |
| 19 | `wilderness-player-alarm` | Wilderness Player Alarm | 221,682 | BSD-2-Clause | Combat & Skilling Vitals, GIM Utilities | `restricted` (presence flash OK; **no level-range/scout info** `R23`) |
| 20 | `port-tasks` | Port Tasks | 216,241 | BSD-2-Clause | Quest Route, Combat & Skilling Vitals | `allowed, with precedent` (world + map route overlays) |
| 21 | `hunter-rumours` | Hunter Rumours | 216,033 | BSD-2-Clause | Combat & Skilling Vitals | `allowed, with precedent` (saved master contracts & block-list UX) |
| 22 | `fight-cave-waves` | Fight Cave Waves | 215,835 | BSD-2-Clause | Compliance benchmark (`R22`) | Static wave reference `allowed`; active Jad/Zuk prayer helpers `forbidden` |
| 23 | `inventory-setups` | Inventory Setups | 213,341 | BSD-2-Clause | Return Sets, Bank Views, All 7 (Donate) | Covered in **Sections 3.2 & 4.9** (`allowed, with precedent`) |
| 24 | `skills-tab-progress-bars` | Skills Progress | 208,460 | BSD-2-Clause | Combat & Skilling Vitals, Build Guard | `allowed, with precedent` (child widget bars under native tooltips) |
| 25 | `totem-fletching` | Totem Fletching | 202,441 | BSD-2-Clause | Combat & Skilling Vitals | `allowed, with precedent` (Auburnvale skilling session overlays) |
| 26 | `shortest-path` | Shortest Path | 194,698 | BSD-2-Clause (template placeholder) | Quest Route, GIM Utilities, Combat & Skilling Vitals | `allowed, with precedent` (`PluginMessage` namespace `shortestpath`) |
| 27 | `spawnpredictor` | Fight Caves Spawn Predictor | 194,494 | BSD-2-Clause | Compliance benchmark (`R22`) | Legacy wave-rotation clock; do not build new PvM predictors (`R22`) |
| 28 | `equipment-inspector` | Equipment Inspector | 189,584 | BSD-2-Clause | Player Compare, GIM Utilities | `restricted` (**never** add PvP target value/scouting `R23`) |
| 29 | `radius-markers` | Radius Markers | 188,946 | BSD-2-Clause | Combat & Skilling Vitals | `restricted` (user-configured radii OK; no auto boss danger zones `R22`) |
| 30 | `customizable-xp-drops` | Customizable XP drops | 185,082 | BSD-2-Clause | Combat & Skilling Vitals (`task-62853f23`), Build Guard | `allowed, with precedent` (`PluginMessage` `customizable-xp-drops`) |
| 31 | `barrows-door-highlighter` | Barrows Doors Highlighter | 181,758 | BSD-2-Clause | None (niche minigame) | `allowed, with precedent` |
| 32 | `varlamore-house-thieving` | House Thieving Varlamore | 174,764 | **MIT License** | Combat & Skilling Vitals | `allowed, with precedent` (AFK thieving distraction alerts + sound mute) |
| 33 | `wilderness-multi-lines` | Wilderness Lines | 173,766 | BSD-2-Clause | Combat & Skilling Vitals, Return Sets | `allowed, with precedent` (static 20/30 wildy & spear-multi lines) |
| 34 | `visual-metronome` | Visual Metronome | 162,428 | BSD-2-Clause | Combat & Skilling Vitals | `restricted` (generic tick cycle OK; no boss attack-counter sync `R22`) |
| 35 | `hotkeyable-menu-swaps` | Custom Menu Swaps | 161,493 | BSD-2-Clause | Return Sets, Bank Views | `restricted` (**no** Construction, Blackjacking, or PvP spell/attack swaps `R24`/`R23`) |
| 36 | `cox-additions` | CoX Timers & Additions | 157,106 | BSD-2-Clause | None (raid splits) | New high-end raid boss plugins `forbidden` (`R22`) |
| 37 | `thrall-helper` | Spell Reminder | 145,937 | BSD-2-Clause | Combat & Skilling Vitals (`task-5adcb817`, `task-cc241f11`) | `allowed, with precedent` (own buff/thrall/Death Charge expiry alerts) |
| 38 | `barracuda-trials-pathfinder` | Barracuda Trials Pathfinder | 145,505 | BSD-2-Clause | Quest Route (async pathing architecture) | `allowed, with precedent` (background-thread A* + snapshot render `R21`) |
| 39 | `kitten-tracker` | Kitten Tracker | 143,688 | BSD-2-Clause | Combat & Skilling Vitals | `allowed, with precedent` (interface-stall-aware growth/feed timer) |
| 40 | `tictac7x-charges` | Item Charges Improved | 136,971 | BSD-2-Clause | Return Sets, Bank Views, GIM Utilities, Vitals | `allowed, with precedent` (100+ charged items & containers) |
| 41 | `loot-lookup` | Loot Lookup | 134,521 | BSD-2-Clause | Quest Route, GIM Utilities, Bank Views | `allowed, with precedent` (`OkHttpClient` to OSRS Wiki API + Shift menu gate) |

---

### 5.2 Per-Plugin Breakdown (Ranks #1–#22)

#### #1 Quest Helper (`quest-helper` — 542,800 installs)
* **Repo & Licence:** [`Zoinkwiz/quest-helper`](https://github.com/Zoinkwiz/quest-helper/tree/02315c942aa4aa27f66ab7e01c4406c6f7093113) @ `02315c94` · **BSD-2-Clause** [23].
* **What It Does:** Step-by-step quest, diary, and miniquest overlay guide with object/NPC/dialog highlights, puzzle solvers, per-step required/recommended items, `Shortest Path` routing, and right-click `Go to NER...` (*Not Enough Runes*) item source lookup [23].
* **What Players Love:** Zero-wiki-tab questing and cross-plugin handoffs (*Shortest Path* + *Not Enough Runes*). What pure/ironman players still miss: **multi-quest aggregated shopping trips** and **pure XP-cap safety checks across transitive prerequisites** (which is *Quest Route*'s exact wedge!).
* **Fit in Our Plugins:** **Quest Route** (`questpath-plugin`) & **Build Guard**.
* **Ranked Features Worth Building:** (1) Once upstream [`quest-helper#2756`](https://github.com/Zoinkwiz/quest-helper/pull/2756) lands, add a `"Start in Quest Helper"` `PluginMessage` button on Quest Route's active quest (**High Value / Low Effort**); (2) Right-click any missing item in Quest Route / GIM Shopping to open item drop/shop breakdown inline (**Medium Value / Low Effort** — already partially in Quest Route).
* **Hub-Rule Notes (`runelite-compliance`):** **Never** reflect into `QuestHelperPlugin` (`R06` — `QuestHelperBridge` reflection is an automatic rejection [4]); use `PluginMessage` only. **Verdict: `allowed, with precedent`** (via `PluginMessage`).

#### #2 117 HD (`117hd` — 369,984 installs)
* **Repo & Licence:** [`117HD/RLHD`](https://github.com/117HD/RLHD/tree/f5be256078b5e398089aa73e48116c7f95dc329f) @ `f5be2560` · **BSD-2-Clause** for code, **custom third-party texture restrictions** in `000_licenses.txt` (`R17`) [24].
* **What It Does & What Players Love:** Custom OpenGL GPU renderer with dynamic lighting, shadows, water/sky shaders, and seasonal themes [24].
* **Fit in Our Plugins:** **None** for graphics; **Template** lesson on `THIRD_PARTY_NOTICES.md` asset licensing (`R17`) and low-end FPS budgeting (`task-c0e8c912` — our overlays must stay cheap alongside 117 HD!).
* **Ranked Features Worth Building:** None (out of scope).
* **Hub-Rule Notes:** Uses LWJGL/GPU hooks under special maintainer oversight; ordinary Hub plugins must never touch `org.lwjgl` (`R11`). **Verdict: out of scope**.

#### #3 Sailing (`sailing` — 364,566 installs)
* **Repo & Licence:** [`LlemonDuck/sailing`](https://github.com/LlemonDuck/sailing/tree/850814f1a33b403d18169faf511ec46ab3c5fa5a) @ `850814f1` · **BSD-2-Clause** [25].
* **What It Does:** All-purpose Sailing skill QoL: highlights rapids & trimmable sails, mutes crewmate overhead text (`None` / `Other boats` / `All`), deprioritizes sail clicks when not at the helm, prioritizes Cargo Hold clicks, solves Weather Station / Current Duck charting, and labels cargo crates with destination ports [25].
* **What Players Love:** Immediate release-week coverage of OSRS's newest skill, especially **destination labels drawn directly on cargo items** and **trimmable sail alerts**.
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (Sailing overhead skilling badge: trimmable sail alert, cargo hold space `Inv + Cargo Hold` just like Log Basket / Fish Barrel!) & **Quest Route** / **GIM Utilities** (Sailing level & sea-charting requirements, cargo hold item container scanning).
* **Ranked Features Worth Building:** (1) **Sailing Skilling Badge & Cargo Hold Fill Bar + "Trim Sails" Voice/Sound Alert** in **Combat & Skilling Vitals** (**High Value / Medium Effort**); (2) **Include Sailing Cargo Hold in `::find` & Bank Views** (**Medium Value / Low Effort**).
* **Hub-Rule Notes:** Menu deprioritization outside PvP/Construction/Blackjacking (`MenuEntry.setDeprioritized(true)`) is **Verdict: `allowed, with precedent`** (`850814f1`).

#### #4 Tile Packs (`tile-packs` — 350,843 installs)
* **Repo & Licence:** [`TrevorMDev/tile-packs`](https://github.com/TrevorMDev/tile-packs/tree/2af4aee99b5b05b10fb21e8e2d64f0a3dda8432d) @ `2af4aee9` · **BSD-2-Clause** (Flaticon icon credits in README) [27].
* **What It Does & What Players Love:** Curated library of 1-click toggleable ground-marker packs (kept separate from RuneLite's own Ground Markers so disabling a pack never wipes personal tiles!), with guide/YouTube links via `LinkBrowser.browse`, Shift+Right-Click in-pack tile editing, and clipboard JSON import/export [27].
* **Fit in Our Plugins:** **Quest Route** & **Combat & Skilling Vitals** (skilling safe-spots / agility / clues — keeping plugin-managed ground markers isolated from the user's personal `groundMarker` config!).
* **Ranked Features Worth Building:** (1) **Isolated Skilling Tile Presets** (e.g., 2-tick teaks, essence mining, chin traps) toggleable from Vitals' Skilling tab without polluting base Ground Markers (**Medium Value / Low-Medium Effort**).
* **Hub-Rule Notes:** `R22` allows **manual** static tile packs (`groundMarkers` JSON coordinates) because they do not react dynamically to boss state; never dynamically compute "stand here next tick" during boss fights (`R22`). **Verdict: `restricted` (static tile packs only, `allowed, with precedent`)**.

#### #5 Guardians of the Rift Helper (`guardians-of-the-rift-helper` — 328,211 installs)
* **Repo & Licence:** [`DatBear/Guardians-of-the-Rift-Helper`](https://github.com/DatBear/Guardians-of-the-Rift-Helper/tree/cdee9d0d5cf9aa7782bfe8f5c36c20a2b127d11c) @ `cdee9d0d` · **BSD-2-Clause** [40].
* **What It Does & What Players Love:** Active elemental/catalytic altar outlines + countdown timers, portal spawn timers, reward point balance tracker, and configurable game-start / portal alerts [40].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (Runecrafting skilling badge: essence pouch fill + colossal pouch degradation + optional GotR portal/game-start voice line so AFK miners inside GotR don't miss portals!).
* **Ranked Features Worth Building:** (1) **Colossal/Essence Pouch Degradation Warning** on Vitals' Runecrafting badge (**Medium-High Value / Low Effort**).
* **Hub-Rule Notes:** GotR is a **skilling minigame**, not a combat boss (`R22` does not prohibit skilling portal timers). **Verdict: `allowed, with precedent`** (`cdee9d0d`).

#### #6 Tombs of Amascut (`tombs-of-amascut` — 309,063 installs)
* **Repo & Licence:** [`LlemonDuck/tombs-of-amascut`](https://github.com/LlemonDuck/tombs-of-amascut/tree/831c39b9d60f40965d221fe5ac6b4d19d61c97f4) @ `831c39b9` · **BSD-2-Clause** [26].
* **What It Does & What Players Love:** Puzzle solvers (Het mirror, Scabaras tiles), Kephri swarmer, **Deposit Pot Filter**, **Missing Pickaxe exit guard**, **Purple Dry Streak counter**, **Invocation Screenshot to clipboard**, and **Update Changelog popup** [26].
* **Fit in Our Plugins:** **Return Sets** / **Build Guard** ("Forgot required tool/item before entering activity" guard pattern) & **GIM Utilities** (raid dry-streak counter in Discord drop embeds!).
* **Ranked Features Worth Building:** (1) **Dry-Streak / KC-Since-Last-Unique Counter** in **GIM Utilities** drop posts (**Medium Value / Low Effort**); (2) **"Copy Setup Card as PNG to Clipboard"** (like ToA's Invocation Screenshot!) in **Return Sets**, **Player Compare**, and **Bank Views** (**High Value / Low-Medium Effort**).
* **Hub-Rule Notes:** **CRITICAL (`R22`):** *New high-end PvM boss/raid plugins are banned as a blanket policy* (`forbidden-features.md:50`, `#19238`), and note ToA's old `.runelite/tombs-of-amascut` custom `.wav` instruction would today require `Filepath` + `AudioPlayer` (`R01`, `R02`). Copy only the non-combat **PNG-to-clipboard** and **post-chest dry counter** ideas! **Verdict: raid combat helpers `forbidden`; clipboard PNG card & post-loot dry counter `allowed, with precedent`**.

#### #7 WikiSync (`wikisync` — 298,148 installs)
* **Repo & Licence:** [`weirdgloop/WikiSync`](https://github.com/weirdgloop/WikiSync/tree/1ff4ea0653395b552844d658d3668815d82e0a79) @ `1ff4ea06` · **BSD-2-Clause** [41].
* **What It Does & What Players Love:** Syncs quest states, diaries, combat achievements, music tracks, and levels to `sync.runescape.wiki` (and exposes local WebSocket for `oldschool.runescape.wiki` browser pages to highlight met/unmet requirements automatically) [41].
* **Fit in Our Plugins:** **Player Compare**!! Think about that: *Player Compare*'s README currently notes *"No quest points: the hiscores do not carry them"* (`player-compare-plugin/README.md:40`). Optional **opt-in OSRS Wiki RuneLite/WikiSync public lookup** (`https://sync.runescape.wiki/runelite/player/<rsn>/STANDARD`) returns any opted-in player's **exact Quest Points, completed quests, diaries, and CAs**!
* **Ranked Features Worth Building:** (1) **Opt-In WikiSync Public Lookup in `Player Compare`** (`R15` warning toggle, user-triggered on *Compare* button click only!) to compare **Quest Points, Diaries & Combat Achievements** alongside Hiscores! (**Very High Value / Low-Medium Effort**).
* **Hub-Rule Notes:** `R15` requires opt-in (`default false`), `@ConfigItem(warning = "This feature submits your IP address to a 3rd-party server...")`, config gate before `newCall`, and custom `User-Agent`. Never look up nearby PvP players automatically (`R23`). **Verdict: `allowed, with precedent`**.

#### #8 Better NPC Highlight (`better-npc-highlight` — 290,808 installs)
* **Repo & Licence:** [`riktenx/better-npc-highlight`](https://github.com/riktenx/better-npc-highlight/tree/a6d940ef3431902f808229c235e3a0ceb353d65f) @ `a6d940ef` · **BSD-2-Clause** (maintained by Hub reviewer `riktenx`!) [42].
* **What It Does & What Players Love:** 9 independent highlight style presets (Hull, Tile, True Tile, SW Tile, Outline, Area) each with its own NPC name/ID list, color, stroke width, dead-NPC ignore exclusion list, and tick/second respawn timers [42].
* **Fit in Our Plugins:** **Quest Route** (highlighting shopkeepers / monster-drop stops cleanly with True Tile / Outline choices and ignoring dying animations).
* **Ranked Features Worth Building:** (1) **Ignore-Dead-NPCs Check (`npc.isDead()` / health==0)** on **Combat & Skilling Vitals** target readout and **Quest Route** monster highlights (**Medium Value / Trivial Effort**).
* **Hub-Rule Notes:** Track NPCs via `NpcSpawned` / `NpcDespawned` (`R21`), never scene scans; never use for boss attack prediction (`R22`) or player highlighting (`R23`). **Verdict: `allowed, with precedent`**.

#### #9 The Gauntlet (`the-gauntlet` — 269,295 installs)
* **Repo & Licence:** [`LlemonDuck/the-gauntlet`](https://github.com/LlemonDuck/the-gauntlet/tree/bf0246abf6dc04ce5541264c10e663536f9864c2) @ `bf0246ab` · **BSD-2-Clause** [43].
* **What It Does & What Players Love:** Prep-phase resource node icons/minimap markers, **remaining resource infobox counters** (bark, ore, linum, grym leaf, weapon frames, shards, fish), and prep/total timer [43].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (pattern inspiration: **countdown-to-zero resource infoboxes** that disappear automatically as each item quota is gathered!).
* **Ranked Features Worth Building:** (1) **"Hide Completed Lines / Auto-Shrink Shopping Overlay"** option in **Quest Route** & **Combat & Skilling Vitals** Goals (**Medium Value / Low Effort**).
* **Hub-Rule Notes:** Notice how *The Gauntlet* v2.0 stripped Hunllef prayer/attack helpers to comply with Jagex's 2022 guidelines (`R22`), keeping only prep-room resource tracking! **Verdict: prep/resource counters `allowed, with precedent`; Hunllef boss mechanics `forbidden` (`R22`)**.

#### #10 Zulrah Plugin (`zulrah-helper` — 260,167 installs)
* **Repo & Licence:** [`while-loop/runelite-plugins`](https://github.com/while-loop/runelite-plugins/tree/d1d24f0a3dbab15a7f0f6fcae1ad9f0c2e6186f4) @ `d1d24f0a` · **BSD-2-Clause** [44].
* **What It Does & What Players Love:** Sidebar interactive rotation diagram with hotkeys to manually select phases — explicitly stating *"does NOT use any game state information to inform about Zulrah rotations"* [44].
* **Fit in Our Plugins:** **Compliance benchmark (`R22`)** — proves `forbidden-features.md:43` (*"unless it is a manually triggered external helper"*).
* **Ranked Features Worth Building:** None (we avoid boss helpers to stay squarely outside `R22`).
* **Hub-Rule Notes:** Reading boss spawns/animations to advance a rotation chart is `forbidden` (`R22`); static manual reference diagrams are `restricted` (`allowed` only when 100% decoupled from `Client` state).

#### #11 Mahogany Homes (`mahogany-homes` — 247,867 installs)
* **Repo & Licence:** [`TheStonedTurtle/Mahogany-Homes`](https://github.com/TheStonedTurtle/Mahogany-Homes/tree/7ec419eed23dbd8f3970c40bbe0b03d5b951a0dd) @ `7ec419ee` · **BSD-2-Clause** [45].
* **What It Does & What Players Love:** Highlights current contract home on world map/hint arrow, overlays exact planks + steel bars needed, highlights broken furniture objects, and tracks session contracts/hr & points/hr [45].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (**Plank Sack** contents tracking alongside Log Basket / Fish Barrel / Coal Bag on the Construction skilling badge!).
* **Ranked Features Worth Building:** (1) **Plank Sack Capacity & Contents Line** in **Combat & Skilling Vitals** (matching `#40 Item Charges Improved` / `#58 plank-sack` 106k installs!) (**High Value / Low Effort**).
* **Hub-Rule Notes:** Remember `R24`: **No menu modifications for Construction** (`forbidden-features.md:67`)! Highlighting objects and tracking Plank Sack counts is 100% read-only. **Verdict: `allowed, with precedent`** (never touch Construction menus!).

#### #12 Tempoross (`tempoross` — 239,165 installs)
* **Repo & Licence:** [`nmlynch94/runelite-external-plugins`](https://github.com/nmlynch94/runelite-external-plugins/tree/96ddee1178127c982fd94d59fbc6fdc56ab6a308) @ `96ddee11` · **BSD-2-Clause** (`CasvM`) [46].
* **What It Does & What Players Love:** Double-spot timers, wave/fire alerts, cooked+raw fish count vs boss energy %, and configurable **Pie chart / Game ticks / Seconds** timer styles [46].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (offering **Pie / Seconds / Ticks** timer display choice on Vitals' boost/aggression/skilling timers).
* **Ranked Features Worth Building:** (1) **Seconds vs Game-Ticks Toggle** for Vitals' boost & aggression timers (**Low-Medium Value / Low Effort**).
* **Hub-Rule Notes:** Skilling boss (`R22` permits skilling minigame/boss object highlights like Tempoross/Wintertodt/Zalcano). **Verdict: `allowed, with precedent`**.

#### #13 Hub Party Panel (`party-panel` — 238,998 installs)
* **Repo & Licence:** [`TheStonedTurtle/party-panel`](https://github.com/TheStonedTurtle/party-panel/tree/056b0cf7d9d8b338f9b7cb5efc15a1e4606962df) @ `056b0cf7` · **BSD-2-Clause** [47].
* **What It Does & What Players Love:** Sidebar cards for RuneLite Party members showing live Inventory, Equipment, **Active Prayers**, HP/Prayer/Run/Spec, Boosted/Base stats, and Discord avatars [47].
* **Fit in Our Plugins:** **GIM Utilities** (**Direct competitor — GIM Utilities already beats it for GIMs** by persisting offline member cards, Hiscores fallback, Banks, Group Storage, and `::find`! Two small features Party Panel has that users love: **Active Prayers indicator** and **Rune Pouch contents** on member cards).
* **Ranked Features Worth Building:** (1) **Rune Pouch & Quiver Contents** in GIM Utilities `::find` & member cards (**Medium-High Value / Low Effort**).
* **Hub-Rule Notes:** **CRITICAL TRAP (`R24`, `#19833`):** Users on `party-panel/issues` repeatedly ask for "auto-join party on login" — **DO NOT BUILD THIS!** Maintainers closed `Party Smarty` (`#19833`) stating *"Auto joining parties is a rejected feature"* [3]. Joining a party must always require a manual click per session (or explicit button press). **Verdict: member cards `allowed, with precedent`; auto-join party `forbidden` (`R24`)**.

#### #14 Easy Giants' Foundry (`easy-giantsfoundry` — 231,869 installs)
* **Repo & Licence:** [`Toofifty/easy-giantsfoundry`](https://github.com/Toofifty/easy-giantsfoundry/tree/9324c7f55cba4c0fc5245a7bc85f3db521a8cceb) @ `9324c7f5` · **BSD-2-Clause** (`dillydill123` template header; multi-author contributors in README) [48].
* **What It Does & What Players Love:** Best mould highlight, crucible alloy quality, actions-remaining before heat leaves zone, and 4-color tool state (**Green** right temp, **Orange** 1 action left, **Red** wrong temp, **Cyan** click for sweet-spot bonus!) [48].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (the **"1 action before threshold" amber pre-warning** + **sweet-spot voice/chime cue** UX pattern).
* **Ranked Features Worth Building:** None directly (dedicated minigame plugin already covers Foundry well; reuse its 4-state color language in Vitals).
* **Hub-Rule Notes:** Read-only widget/varbit overlays on Smithing minigame. **Verdict: `allowed, with precedent`**.

#### #15 Banked Experience (`banked-experience` — 227,375 installs)
* **Repo & Licence:** [`TheStonedTurtle/banked-experience`](https://github.com/TheStonedTurtle/banked-experience/tree/983d5e04220507f3fb63f76ff0b7f83d0ed32e96) @ `983d5e04` · **BSD-2-Clause** [49].
* **What It Does & What Players Love:** Scans Bank + Seed Vault + Looting Bag + Inventory for skilling inputs (logs, ores, herbs, bones, planks, gems), lets users pick per-item processing Activities, cascades output items (logs → unstrung bows → strung bows), shows required secondaries, and computes target level reached [49]. Top GitHub issue pain points: **does not cap XP by owned secondaries** (e.g., 500 avantoe + only 120 mort myre fungi), **requires manual refresh button**, and **has zero Group Ironman shared-bank/storage banked XP**! [49]
* **Fit in Our Plugins:** **GIM Utilities** & **Quest Route** (**Already active on `task-51ab0f29`!** Make sure `task-51ab0f29` solves Banked Experience's two biggest user complaints: **secondary-ingredient bottleneck capping** and **team-wide GIM Bank + Group Storage banked XP**, plus pure XP-cap warnings for **Build Guard**!). Also **Bank Views** ("Skilling XP Tiers" view!).
* **Ranked Features Worth Building:** (1) **"Secondary-Capped" vs "Uncapped" Toggle** in `task-51ab0f29` (**High Value / Low Effort**); (2) **"Banked Skilling XP" Grouping View** in **Bank Views** (**High Value / Medium Effort**).
* **Hub-Rule Notes:** Pure read-only container math; persist bank snapshot via `Filepath` (`R02`) scoped per `RSProfile` (`R20`) so users don't lose banked XP across restarts (fixing Banked Experience's session-reset limitation!). **Verdict: `allowed, with precedent`**.

#### #16 Mastering Mixology (`mastering-mixology` — 225,692 installs)
* **Repo & Licence:** [`hex-agon/mastering-mixology`](https://github.com/hex-agon/mastering-mixology/tree/10f4ceda7fb044f006d0aecc449afcf2339acfa0) @ `10f4ceda` · **BSD-2-Clause** [50].
* **What It Does & What Players Love:** Appends mox/aga/lye recipes to the Mixology HUD, highlights stations/digweed, identifies unrefined/refined potions in inventory, and tracks resin progress toward rewards (Potion Storage, Prescription Goggles, Chugging Barrel) [50].
* **Fit in Our Plugins:** **Bank Views** & **GIM Utilities** (including **Chugging Barrel** & **Potion Storage** awareness, plus Mixology paste/herb values in Bank Views' Herblore setup!).
* **Ranked Features Worth Building:** (1) **Mixology Paste Value Column / Filter** in **Bank Views** Herblore setup for Ironmen deciding which low-tier herbs to turn into mox/aga/lye paste! (**High Value / Low-Medium Effort**).
* **Hub-Rule Notes:** Skilling minigame overlay + static herb-to-paste lookup table. **Verdict: `allowed, with precedent`**.

#### #17 Rogues' Den (`rogues-den` — 224,984 installs)
* **Repo & Licence:** [`nightfirecat/plugin-hub-plugins`](https://github.com/nightfirecat/plugin-hub-plugins/tree/3ece9e0401f5ebac9da2762015449d5e68bb0bfc) @ `3ece9e04` · **BSD-2-Clause** [51].
* **What It Does & What Players Love:** Static tile & obstacle markers through the Rogues' Den maze for earning the Rogue outfit in ~30 minutes [51].
* **Fit in Our Plugins:** **Bank Views** (Rogue outfit is already one of Bank Views' 17 skilling outfits!).
* **Ranked Features Worth Building:** None needed.
* **Hub-Rule Notes:** Static skilling maze markers. **Verdict: `allowed, with precedent`**.

#### #18 Bank Tag Layouts (`bank-tag-layouts` — 222,761 installs)
* **Repo & Licence:** [`geheur/bank-tag-custom-layouts`](https://github.com/geheur/bank-tag-custom-layouts/tree/d26417d9c6b47f74cdbb685241987ddfd56a7706) @ `d26417d9` · **BSD-2-Clause** · Note: uses legacy `build=gradle` [52].
* **What It Does & What Players Love:** Pioneered free-positioned 2D bank layouts, duplicate item slots, layout placeholders for unowned items, and auto-layout from worn gear + inventory — **since upstreamed into RuneLite's built-in `BankTagsPlugin` (`LayoutManager` / `Layout`)**! [9][52]
* **Fit in Our Plugins:** **Bank Views** & **Return Sets** (both already export to core `BankTagsPlugin` `LayoutManager`! Important lesson from *Inventory Setups* README: target **core `net.runelite.client.plugins.banktags.tabs.LayoutManager`** rather than depending on the external `bank-tag-layouts` Hub plugin, so Potion Storage works natively and `build=standard` passes `reviewbot`!).
* **Ranked Features Worth Building:** (1) **ZigZag 2-Column Inventory Auto-Layout Option** (for 1-tick PvP/PvM gear switches!) when exporting from **Return Sets** & **Bank Views** to `LayoutManager` (**High Value / Low Effort**).
* **Hub-Rule Notes:** Injecting core `TagManager` / `LayoutManager` with `@PluginDependency(BankTagsPlugin.class)` is 100% supported by `build=standard` because `BankTagsPlugin` is in `runelite-client`! **Verdict: `allowed, with precedent`**.

#### #19 Wilderness Player Alarm (`wilderness-player-alarm` — 221,682 installs)
* **Repo & Licence:** [`adhansen/plugin-repo`](https://github.com/adhansen/plugin-repo/tree/cbddd45029e84197c9d485b140d2a16af77cdef2) @ `cbddd450` · **BSD-2-Clause** [53].
* **What It Does & What Players Love:** Flashes the screen / triggers RuneLite notification when any non-friend/non-clan player renders nearby in the Wilderness (huge for HCIMs/GIMs doing wildy clues, prayer altar, or stars) [53].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (optional **"Wilderness Skiller Alert"** voice/flash when mining a Wilderness star, fishing dark crabs, or hunting black chinchompas!).
* **Ranked Features Worth Building:** (1) **Opt-In "Player Nearby While Wilderness Skilling" Alert** in **Combat & Skilling Vitals** (**Medium-High Value / Low Effort**).
* **Hub-Rule Notes:** **CRITICAL (`R23` — PvP Restrictions):** `forbidden-features.md:60-61` bans **player group summaries (attackable counts, prayer usage)** and **level-based PvP player indicators (highlighting attackable players or those within combat-level range)** [4]! An undifferentiated boolean presence alert ("another player spawned in render range") is allowed (`wilderness-player-alarm`), whereas filtering/coloring by *"can attack my combat level"* is **forbidden** (`R23`)! **Verdict: `restricted` (undifferentiated presence alert only; zero combat-level-range filtering)**.

#### #20 Port Tasks (`port-tasks` — 216,241 installs)
* **Repo & Licence:** [`coopermor/port-tasks`](https://github.com/coopermor/port-tasks/tree/0e13530c77b8c599db9d880330022920759d74c1) @ `0e13530c` · **BSD-2-Clause** (co-authored by Hub maintainer `coopermor`!) [54].
* **What It Does & What Players Love:** Auto-tracks Sailing courier tasks, highlights shared cargo ledgers, and plots sea routes on both the world map and 3D world [54].
* **Fit in Our Plugins:** **Quest Route** (clean reference by a Hub maintainer for rendering multi-stop world-map + in-world route overlays cleanly under `build=standard`!).
* **Ranked Features Worth Building:** None directly (complements Quest Route).
* **Hub-Rule Notes:** Co-authored by maintainer `coopermor` — gold-standard reference for `gameval` IDs and `Overlay` cleanup (`R14`, `R21`). **Verdict: `allowed, with precedent`**.

#### #21 Hunter Rumours (`hunter-rumours` — 216,033 installs)
* **Repo & Licence:** [`geel9/runelite-hunter-rumours`](https://github.com/geel9/runelite-hunter-rumours/tree/e457974c1ccc7cc64cceed2caddc08c5aac32a43) @ `e457974c` · **BSD-2-Clause** [55].
* **What It Does & What Players Love:** Tracks active Varlamore Hunter Guild rumour plus the stored rumour of every guild master so players can maintain optimal block lists, highlights traps, and tracks pity/rare-piece rate [55].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (Hunter skilling badge: active rumour creature + catches until guaranteed rare part pity threshold, plus **Huntsman's Kit** awareness!).
* **Ranked Features Worth Building:** (1) **Hunter Trap State & Rumour Pity Counter** on Vitals' Hunter skilling badge (**Medium-High Value / Medium Effort**).
* **Hub-Rule Notes:** Skilling varbit/chat tracking + trap object state (`GameObjectSpawned`). **Verdict: `allowed, with precedent`**.

#### #22 Fight Cave Waves (`fight-cave-waves` — 215,835 installs)
* **Repo & Licence:** [`nightfirecat/plugin-hub-plugins`](https://github.com/nightfirecat/plugin-hub-plugins/tree/07d00f695ddf26801e7e989471d404c98770c3a2) @ `07d00f69` · **BSD-2-Clause** [56].
* **What It Does & What Players Love:** Compact overlay listing monsters in the current and next wave of Fight Caves / Inferno (pure deterministic wave composition table, not spawn-tile or attack-style prediction) [56].
* **Fit in Our Plugins:** None (keep Combat Vitals clear of Fight Caves / Inferno wave helpers per `R22`).
* **Ranked Features Worth Building:** None.
* **Hub-Rule Notes:** `R22` explicitly applies to wave-based minigames (Fight Caves, Inferno, Colosseum); do not add wave/boss mechanics to our plugins. **Verdict: leave to existing plugin**.


---

### 5.3 Per-Plugin Breakdown (Ranks #23–#41)

#### #23 Inventory Setups (`inventory-setups` — 213,341 installs)
* Covered in full in **Section 3.2** (Donate Button Precedent) and **Section 4.9** (Named Plugin Deep Dive) [9][10].

#### #24 Skills Progress (`skills-tab-progress-bars` — 208,460 installs)
* **Repo & Licence:** [`m0bilebtw/skills-tab-progress-bars`](https://github.com/m0bilebtw/skills-tab-progress-bars/tree/c421ff74691c8ccbe35f99e602a32cd94614afbe) @ `c421ff74` · **BSD-2-Clause** [57].
* **What It Does & What Players Love:** Draws thin XP/goal progress bars directly inside each skill tile of the in-game Stats tab (using native child `Widget`s so bars render *underneath* OSRS hover tooltips rather than covering them!), with options for virtual levels, in-game XP goal bars, hover-only mode, and **darkening 99 / 200M / custom-threshold skills** [57].
* **Fit in Our Plugins:** **Build Guard**!! Think how clean this is: **tinting or badging capped / zero-XP skills directly inside the Stats tab** (e.g., a subtle red lock strip on `1 Defence` and `52 Prayer` via child `WidgetType.RECTANGLE`, rendering *beneath* native tooltips just like `SkillsTabProgressBarsPlugin`!) & **Combat & Skilling Vitals** (in-game Stats tab goal bar).
* **Ranked Features Worth Building:** (1) **Stats-Tab Cap Lock / Headroom Bar** in **Build Guard** (**High Value / Low-Medium Effort**).
* **Hub-Rule Notes:** Creating passive visual `WidgetType.RECTANGLE` children without altering click zones or `setAction` respects `R24` (*"No moving or resizing click zones"* [4]) and removes cleanly in `shutDown()` (`R21`). **Verdict: `allowed, with precedent`** (`c421ff74`).

#### #25 Totem Fletching (`totem-fletching` — 202,441 installs)
* **Repo & Licence:** [`TheRealGuru/totem-fletching`](https://github.com/TheRealGuru/totem-fletching/tree/7c3b416a34bc57ef1d32d737acd0059818c0727a) @ `7c3b416a` · **BSD-2-Clause** [58].
* **What It Does & What Players Love:** Overlays optimal animal carving choices, decoration count, ent-trail step tiles, and claimable offering points for Varlamore's Vale Totems fletching activity [58].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (Fletching skilling badge: recognizing Auburnvale totem carving + knife/log counts so Vitals doesn't show `"Not fletching"` mid-run!).
* **Ranked Features Worth Building:** (1) **Varlamore Skilling Activity Recognition** (Vale Totems, Mastering Mixology, Wealthy Citizens) in Vitals' skilling activity detector (**Medium-High Value / Low Effort**).
* **Hub-Rule Notes:** Skilling minigame overlay. **Verdict: `allowed, with precedent`**.

#### #26 Shortest Path (`shortest-path` — 194,698 installs)
* **Repo & Licence:** [`Skretzo/shortest-path`](https://github.com/Skretzo/shortest-path/tree/497a5f56f964b45b5625987a6fcc1139f86c5864) @ `497a5f56` · **BSD-2-Clause** (Note: repo's own `LICENSE` still has literal `<YEAR>, <COPYRIGHT HOLDER>` — never copy its `LICENSE` text; we only communicate with it via `PluginMessage`!) [59].
* **What It Does & What Players Love:** Global A* world/minimap/scene pathfinder factoring agility shortcuts, fairy rings, spirit trees, jewellery, teleports, boats, and quest unlocks, with a documented **`PluginMessage` API (`shortestpath` namespace: `path` / `clear`)** [59].
* **Fit in Our Plugins:** **Already integrated** in **Quest Route**, **GIM Utilities**, and **Combat & Skilling Vitals** (`LESSONS.md #5`), and slated for extraction into `template/modules/shortest-path`! Extending it to **Active Shooting Stars** (Section 3.1) and **Emote Clue STASH routing** in **Bank Views** is a natural win.
* **Ranked Features Worth Building:** (1) **Extract `shortest-path` Template Module** (`BACKLOG.md:48`) + wire **Route to Star** in **Combat & Skilling Vitals** (**High Value / Low Effort**).
* **Hub-Rule Notes:** Always post `PluginMessage("shortestpath", ...)` **on `clientThread`** (`LESSONS.md #5` — Shortest Path asserts the client thread!). **Verdict: `allowed, with precedent`**.

#### #27 Fight Caves Spawn Predictor (`spawnpredictor` — 194,494 installs)
* **Repo & Licence:** [`damencs/spawn-predictor`](https://github.com/damencs/spawn-predictor/tree/8c5a34d4c88407cda7a6c60d8014018163d97974) @ `8c5a34d4` · **BSD-2-Clause** [60].
* **What It Does & What Players Love:** Calibrates UTC server-minute cycles in the TzHaar lobby (`"You may proceed into the Fight Caves"`) and overlays the 15 static Fight Caves wave spawn rotations (`::setrotation` fallback + `RSProfile` wave memory across logouts) [60].
* **Fit in Our Plugins:** **Compliance & UX lesson only** (`RSProfile` state persistence across mid-session logouts).
* **Ranked Features Worth Building:** None (avoid wave/boss predictors per `R22`).
* **Hub-Rule Notes:** Notice v1.1.0 had to remove instant rotation display until a server-minute rollover occurred; new boss/wave predictors face blanket scrutiny under `R22`. **Verdict: do not replicate**.

#### #28 Equipment Inspector (`equipment-inspector` — 189,584 installs)
* **Repo & Licence:** [`botanicvelious/Equipment-Inspector`](https://github.com/botanicvelious/Equipment-Inspector/tree/c6ca872aab8b2138aa4f7bc257c9f8b0e322f88f) @ `c6ca872a` · **BSD-2-Clause** [61].
* **What It Does & What Players Love:** Adds a right-click `"Inspect"` menu option on nearby players (`PlayerComposition.getEquipmentIds()`) to list their visible worn items and icons in a sidebar panel [61].
* **Fit in Our Plugins:** **Player Compare** & **Return Sets** ("Snapshot my own worn gear" already in Return Sets; **be very careful** with inspecting *other* players in **Player Compare**!).
* **Ranked Features Worth Building:** None — keep **Player Compare** strictly Hiscores/WikiSync-based with **no right-click player menu** (`player-compare-plugin/README.md:48`).
* **Hub-Rule Notes:** **CRITICAL (`R23` — PvP Target Scouting):** Computing opponent gear GP risk, loot-drop previews, or combat stats from inspected equipment is **forbidden** (`forbidden-features.md:57-59`: *"No PvP loot drop previews"*, *"No PvP target scouting information"*) [4]. Keeping *Player Compare* free of nearby-player inspection completely avoids `R23` friction. **Verdict: `restricted` (deliberately excluded from Player Compare)**.

#### #29 Radius Markers (`radius-markers` — 188,946 installs)
* **Repo & Licence:** [`Skretzo/runelite-plugins`](https://github.com/Skretzo/runelite-plugins/tree/02effd4f76fbe8e773da1c604b45bc0be7c9f636) @ `02effd4f` · **BSD-2-Clause** [62].
* **What It Does & What Players Love:** Draws user-configured NPC spawn, wander, max/retreat, aggression, attack, and hunt range boxes in scene, minimap, and world map — explicitly noting *"does NOT automatically detect the radius regions for you"* [62].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (already draws optional 21×21 NPC aggression area lines matching base client's `NPC Aggression Timer`!).
* **Ranked Features Worth Building:** None beyond Vitals' existing aggression lines.
* **Hub-Rule Notes:** Manual user-placed radii are allowed; automatic boss attack-range / safe-tile computation is **forbidden** (`R22`). **Verdict: `restricted` (manual radii only)**.

#### #30 Customizable XP drops (`customizable-xp-drops` — 185,082 installs)
* **Repo & Licence:** [`l2-/template-plugin`](https://github.com/l2-/template-plugin/tree/433cc8502a017bc05bf7805d43d0e62071505dcc) @ `433cc850` · **BSD-2-Clause** [63].
* **What It Does & What Players Love:** Custom font/size/speed/player-attached XP drops, offensive-prayer coloring, **predicted hit calculation from Hitpoints/skill XP drops** (with per-boss XP multiplier tables), party predicted hits, right-click XP orb settings import/export, and a public **`PluginMessage` broadcast (`namespace = "customizable-xp-drops"`, `name = "predicted-hit"`)**! [63]
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (**Active `task-62853f23` is adding predicted hits!** Consuming `PluginMessage("customizable-xp-drops", "predicted-hit")` when Customizable XP Drops is enabled — or sharing the same XP-multiplier math cleanly — ensures zero duplicate/conflicting predicted-hit overlays when a user runs both plugins!). Also **Build Guard** (coloring or flashing an XP drop if a soft-capped skill gains XP!).
* **Ranked Features Worth Building:** (1) **Optional `customizable-xp-drops` `PluginMessage` Compatibility** in **Combat & Skilling Vitals** (`task-62853f23`) (**Medium Value / Low Effort**).
* **Hub-Rule Notes:** Local predicted hit from own XP drop is allowed (`433cc850`); **never** log cumulative PvP DPS/damage-dealt history against players (`forbidden-features.md:161`). **Verdict: `allowed, with precedent`**.

#### #31 Barrows Doors Highlighter (`barrows-door-highlighter` — 181,758 installs)
* **Repo & Licence:** [`hansjm10/Barrows-Door-Highlighter`](https://github.com/hansjm10/Barrows-Door-Highlighter/tree/a07574bbfc18be74f76d25e5b194048026fd54b2) @ `a07574bb` · **BSD-2-Clause** (credits `iBelg`) [64].
* **What It Does & What Players Love:** Highlights locked vs unlocked crypt doors in Barrows tunnels [64].
* **Fit in Our Plugins:** None (GIM Utilities already tracks Barrows chest loot events).
* **Ranked Features Worth Building:** None.
* **Hub-Rule Notes:** Legacy Barrows varbit/wall-object highlight. **Verdict: `allowed, with precedent`**.

#### #32 House Thieving Varlamore (`varlamore-house-thieving` — 174,764 installs)
* **Repo & Licence:** [`sololegends/runelite-varlamore-house-thieving`](https://github.com/sololegends/runelite-varlamore-house-thieving/tree/ed8c58e1e9dbc73508187c1d88000c61115aee6e) @ `ed8c58e1` · **MIT License** (`Copyright (c) 2023 Benjamin Zeigler` — note MIT, not BSD-2; permissive, cite MIT in `THIRD_PARTY_NOTICES.md` if ever referencing code, while keeping our root `LICENSE` exact BSD-2 per `R17`!) [65].
* **What It Does & What Players Love:** Highlights distracted Wealthy Citizens, escape windows, and locked chests during Varlamore semi-AFK thieving, with audio/notification alerts on citizen distraction & homeowner return [65].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (Thieving alerts! Vitals already alerts on stopped thieving, full coin pouches, and broken dodgy necklace; adding **Wealthy Citizen distracted / homeowner returning** voice lines makes Vitals' `"Skiller"` preset cover OSRS's most popular AFK thieving method!).
* **Ranked Features Worth Building:** (1) **Varlamore Wealthy Citizen Distraction & Homeowner Return Alerts** in **Combat & Skilling Vitals** (**High Value / Low-Medium Effort**).
* **Hub-Rule Notes:** Skilling NPC/object state alerts (`NpcSpawned` / overhead text / animation); uses `Notifier` / `AudioPlayer` (`R01`, `R21`). **Verdict: `allowed, with precedent`**.

#### #33 Wilderness Lines (`wilderness-multi-lines` — 173,766 installs)
* **Repo & Licence:** [`Nightfirecat/plugin-hub-plugins`](https://github.com/Nightfirecat/plugin-hub-plugins/tree/c4e74185928dcf6d4f024b2e51a6b7ca5653fb72) @ `c4e74185` · **BSD-2-Clause** [66].
* **What It Does & What Players Love:** Draws ground lines along Wilderness multi-combat boundaries, dragon-spear shove range into multi, and level 20 / level 30 teleport cutoff lines [66].
* **Fit in Our Plugins:** **Return Sets** (static awareness in loadout planner: warning when a locked Wilderness setup carries a lvl-20 teleport like Royal Seed Pod vs lvl-30 glory/slayer ring!).
* **Ranked Features Worth Building:** (1) **20 vs 30 Wilderness Teleport Check** on Wilderness setups in **Return Sets** (**Medium Value / Low Effort**).
* **Hub-Rule Notes:** Static world geometry lines (`c4e74185`) are allowed; never highlight attackable players by Wilderness level (`R23`). **Verdict: `allowed, with precedent`**.

#### #34 Visual Metronome (`visual-metronome` — 162,428 installs)
* **Repo & Licence:** [`vincent0955/Visual-metronome`](https://github.com/vincent0955/Visual-metronome/tree/f2226279d210c1765e876b51f5e1159921695a46) @ `f2226279` · **BSD-2-Clause** [67].
* **What It Does & What Players Love:** Color-cycling box, overhead tick counter (`1..N`), mouse-following tick badge, or true-tile color cycle every `GameTick` (0.6s), with up to 3 independent tick cycles, reset hotkey, and Party tick sync [67].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (`task-5adcb817` prayer/screen markers — an optional subtle 1-tick pulse on Vitals' prayer/side pillar for 1-tick flicking or 3-tick skilling, never tied to boss attacks!).
* **Ranked Features Worth Building:** (1) **Optional Game-Tick Pulse / Tick Counter** on Vitals' Skilling Badge / Prayer Marker (**Low-Medium Value / Low Effort**).
* **Hub-Rule Notes:** **CRITICAL (`R22`):** Generic player `GameTick` metronomes are allowed (`base client Metronome`, `visual-metronome`), whereas **boss attack counters** or **"flinch" timing helpers** synced to NPC animations/spawns are **forbidden** (`forbidden-features.md:41,45`)! **Verdict: `restricted` (unconditional `GameTick` cycle only; zero NPC sync)**.

#### #35 Custom Menu Swaps (`hotkeyable-menu-swaps` — 161,493 installs)
* **Repo & Licence:** [`geheur/More-menu-entry-swaps`](https://github.com/geheur/More-menu-entry-swaps/tree/69c163a4744f719dce160562cafaf42ee1eb5f62) @ `69c163a4` · **BSD-2-Clause** [68].
* **What It Does & What Players Love:** Text/wildcard rules (`option, target`) to prioritize, deprioritize, or hide right-click menu entries, reorder ground item `Take` stacks, and bind hotkeys for bank withdraw/deposit quantities, fairy rings, and occult altars [68].
* **Fit in Our Plugins:** **Return Sets** (already swaps bank `Withdraw-1` for shortfall-1 gear and `Deposit-All` for non-set items!) & **Quest Route** (already prioritizes needed quest ground items!). Lesson: **hotkey-held temporary bank quantity swap** (e.g., hold `Shift`/`Ctrl` in Return Sets to withdraw X supplies).
* **Ranked Features Worth Building:** None urgent beyond `task-ccb9a6b9` bank lock/deposit polish in **Return Sets**.
* **Hub-Rule Notes:** **CRITICAL (`R23` & `R24`):** Never swap/remove menu entries for **Construction**, **Blackjacking**, **PvP attack/cast options**, **spell targeting simplification**, or **conditional NPC/friend status** (`forbidden-features.md:54,62,67-69`) [4]. Bank `Withdraw-*` / `Deposit-*` swaps on existing widget entries are allowed (`base client Menu Entry Swapper` + `Inventory Setups`). **Verdict: `restricted` (bank/non-combat QoL swaps only)**.

#### #36 CoX Timers & Additions (`cox-additions` — 157,106 installs)
* **Repo & Licence:** [`dey0/pluginhub-plugins`](https://github.com/dey0/pluginhub-plugins/tree/48a8c0a1ecbc40541e2e83d9f8793bf5640a63f5) @ `48a8c0a1` · **BSD-2-Clause** [69].
* **What It Does & What Players Love:** Chambers of Xeric room/floor/Olm split timers, Thieving room chest/bat solver, and Vanguards HP balance overlay [69].
* **Fit in Our Plugins:** None (GIM Utilities already logs raid completions/loot).
* **Ranked Features Worth Building:** None.
* **Hub-Rule Notes:** Grandfathered 2021 raid plugin; new high-end raid mechanic helpers are rejected (`R22`). **Verdict: do not build**.

#### #37 Spell Reminder (`thrall-helper` — 145,937 installs)
* **Repo & Licence:** [`PortAGuy/thrall-helper`](https://github.com/PortAGuy/thrall-helper/tree/758de245793d09ea3c765b70a3c3e0dfbe9852e3) @ `758de245` · **BSD-2-Clause** [16].
* **What It Does & What Players Love:** Configurable flashing box / infobox / notification when player-cast **Thralls**, **Death Charge**, **Mark of Darkness**, **Ward of Arceuus**, **Vengeance**, **Corruption**, **Charge**, **Shadow Veil**, or **Vile Vigour** expire (with `"Only on Arceuus/Lunar spellbook"` guard and custom regex triggers) [16].
* **Fit in Our Plugins:** **Combat & Skilling Vitals**!! (`task-cc241f11` is adding *Remaining Casts*, and `task-5adcb817` touches spellbook presets! Adding **Shadow Veil + Dodgy Necklace** together for Thieving, and optional **Thrall / Death Charge / Vengeance / Mark of Darkness expiry voice/badge alerts** guarded by current spellbook varbit `4070` fits Vitals' exact value proposition!).
* **Ranked Features Worth Building:** (1) **Shadow Veil Expiry Alert** in Vitals' Thieving alerts + **Thrall / Death Charge / Mark of Darkness Expiry Alert** in Vitals' Combat alerts (**High Value / Low-Medium Effort**).
* **Hub-Rule Notes:** Tracks **the player's own spell buff expiry** from local chat/varbits (like base client `Timers` plugin, NOT boss mechanics `R22` or opponent freeze timers `R23`!). **Verdict: `allowed, with precedent`** (`758de245` + base client `TimersPlugin`).

#### #38 Barracuda Trials Pathfinder (`barracuda-trials-pathfinder` — 145,505 installs)
* **Repo & Licence:** [`NathanVegetable/barracuda-trial`](https://github.com/NathanVegetable/barracuda-trial/tree/561fe718dbf479513da6a7e76003644874526464) @ `561fe718` · **BSD-2-Clause** [70].
* **What It Does & What Players Love:** Async background A* route plotting (*Relaxed* vs *Efficient* modes) around moving obstacles in Sailing's Tempor Tantrum, Jubbly Jive, and Gwenith Glide trials [70].
* **Fit in Our Plugins:** **Architecture reference** for `task-c0e8c912` (running pathfinding off the client thread via `ScheduledExecutorService` and publishing an immutable `volatile` path snapshot to `Overlay.render()` per `R21`!).
* **Ranked Features Worth Building:** None directly.
* **Hub-Rule Notes:** Textbook async `Overlay` performance (`R21`); skilling trial (not combat boss `R22`). **Verdict: `allowed, with precedent`**.

#### #39 Kitten Tracker (`kitten-tracker` — 143,688 installs)
* **Repo & Licence:** [`pieterjanbuntinx/kitten-tracker`](https://github.com/pieterjanbuntinx/kitten-tracker/tree/7a3bc3f6c3e2cb64fe6a40fef4328ba907bcb168) @ `7a3bc3f6` · **BSD-2-Clause** [71].
* **What It Does & What Players Love:** Tracks kitten 90s growth ticks (accounting for modal interfaces stalling growth!), hunger countdown, stroke/ball-of-wool attention timers, and alerts before a kitten runs away (essential for Ironmen farming Death Runes!) [71].
* **Fit in Our Plugins:** **Combat & Skilling Vitals** (fits right alongside `task-5adcb817` farm/birdhouse run timers as a compact **"Kitten Hungry / Lonely" voice alert** for Ironmen!).
* **Ranked Features Worth Building:** (1) **Optional Kitten Hunger/Attention Voice Alert** in **Combat & Skilling Vitals** (**Medium Value / Low-Medium Effort**).
* **Hub-Rule Notes:** Reads own follower NPC + chat messages (`R21`). **Verdict: `allowed, with precedent`**.

#### #40 Item Charges Improved (`tictac7x-charges` — 136,971 installs)
* **Repo & Licence:** [`TicTac7x/runelite-plugins`](https://github.com/TicTac7x/runelite-plugins/tree/28dd9cc5f6807faf602c4cb2e67b41a47057de4b) @ `28dd9cc5` · **BSD-2-Clause** [17].
* **What It Does & What Players Love:** Unified charge/contents overlays & infoboxes for **100+ items** across Armor (Barrows, Crystal), Jewellery (Blood fury, Celestial ring, Chemistry, Dodgy, Recoil, Suffering, Escape crystal, Ates, Sailors' amulet), Shields/Tomes, Skilling Containers (**Log basket, Forestry kit, Fish barrel, Coal bag, Plank sack, Gem bag, Herb sack, Seed box, Tackle box, Huntsman's kit, Chugging barrel, Reagent pouch, Colossal pouch, Bottomless compost bucket**), and Weapons [17].
* **Fit in Our Plugins:**
  * **Combat & Skilling Vitals** (expanding container-space lines beyond Log Basket / Fish Barrel / Coal Bag / Essence Pouches to include **Plank Sack, Gem Bag, Herb Sack, Seed Box**, plus **Celestial Ring / Amulet of Chemistry / Ring of Forging / Binding Necklace** break alerts!).
  * **Bank Views** (expanding Jewellery view to include **Pendant of Ates, Giantsoul amulet, Sailors' amulet, Alchemist's amulet**, and charged PvM weapons/tomes!).
  * **Return Sets** (checking **Recoil / Suffering / Tentacle / Blowpipe / Serp / Escape Crystal** minimum charges before leaving the bank!).
* **Ranked Features Worth Building:**
  1. **Skilling Jewellery Break / Empty Alerts** (*Binding necklace*, *Amulet of chemistry*, *Ring of forging*, *Celestial ring*, *Bracelet of clay*) in **Combat & Skilling Vitals** (**Very High Value / Low Effort** — matches Dodgy Necklace alert!).
  2. **Gem Bag, Herb Sack & Plank Sack Fill Lines** on Vitals' Mining / Herblore / Construction badges (**High Value / Low Effort**).
  3. **Minimum-Charge Pre-Flight Warning** (e.g., *Ring of recoil < 40*, *Blowpipe scales < 5%*, *Escape crystal missing*) in **Return Sets** (**High Value / Medium Effort**).
  4. **Varlamore & Sailing Teleport Jewellery Families** (*Pendant of Ates*, *Giantsoul*, *Sailors' amulet*) in **Bank Views** Jewellery view (**High Value / Low Effort**).
* **Hub-Rule Notes:** Reads varbits, chat messages, and `Check` dialogs on client thread; persists per-character counts via `ConfigManager.setRSProfileConfiguration` (`R20`). **Verdict: `allowed, with precedent`** (`28dd9cc5`).

#### #41 Loot Lookup (`loot-lookup` — 134,521 installs)
* **Repo & Licence:** [`donth77/loot-lookup-plugin`](https://github.com/donth77/loot-lookup-plugin/tree/58812e18d0f955d597c4894ece0ae23aff1a3a74) @ `58812e18` · **BSD-2-Clause** (co-maintained by Hub reviewer `riktenx`!) [72].
* **What It Does & What Players Love:** Right-click `"Lookup Drops"` on attackable & pickpocketable NPCs (configurable: *Always*, *Hold Shift*, or *Disable*, plus NPC exclusion list), fetching OSRS Wiki drop tables into a List/Grid sidebar with GE vs High Alch prices, rarity color coding, and **Pinned Sections** (e.g., pinning `Uniques` / `Tertiary` to the top with 📌) [72].
* **Fit in Our Plugins:** **Template / UX goldmine** (co-authored by reviewer `riktenx`!):
  1. **`Right-click menu: Always | Hold Shift | Disable`** config pattern — every plugin of ours that adds an in-game `MenuAction.RUNELITE` entry should offer `Hold Shift` so menus stay clean!
  2. **📌 Pinned Sections + Section Filter Popover** for **Bank Views**, **GIM Utilities** Log/Storage, and **Player Compare**.
* **Ranked Features Worth Building:** (1) **`Menu Visibility: Always | Shift-Only | Off`** standard config pattern in `template/` & owned plugins (**Medium-High Value / Low Effort**).
* **Hub-Rule Notes:** Uses injected `OkHttpClient` (`enqueue`, closing `Response`, excluding `image/webp` from `Accept` header because Java `ImageIO` lacks native WebP!) against OSRS Wiki API (`R09`, `R16`). **Verdict: `allowed, with precedent`** (`58812e18`).

---

## 6. Master Ranked Backlog — Features Worth Building (Value vs Effort)

Every item below has been vetted against `runelite-compliance` (`allowed, with precedent`), de-duplicated against active StayPoint tasks (Section 2.1), and routed away from GIM Utilities' 200k-token ceiling (`R05`).

### Tier 1 — Highest ROI (High Player/Board Value · Low to Low-Medium Effort)

| Rank | Feature to Build | Target Plugin / Repo | Inspired By | Value | Effort | Key Compliance / Engineering Guardrail |
|---:|---|---|---|---|---|---|
| **1** | **Opt-In Star Miners Active Stars Card + `!stars` Chat Filter + Shortest Path Button** (replaces keeping *Star Miners* in sidebar) | **Combat & Skilling Vitals** (`combat-vitals-plugin`) | `star-calling-assist`, `shooting-stars-commands`, `shortest-path` | Very High | Low-Med | `R15` opt-in (`false`), IP warning string, user `secret=true` key, repo `User-Agent`, 45s cache, **no `client.hopToWorld`** (`R24`) |
| **2** | **Reusable Support & "What's New" Panel (`Guide` · `Suggest` · `Donate` via `LinkBrowser.browse`)** | **`runelite-plugin-dev` (`template/modules/panel`)** → all 7 plugins | `inventory-setups` v1.26.0 (`#16922`) | High | Low | `LinkBrowser.browse` only (`R07`); **100% free features, zero paywalls (`R25`)**; `hideSupportLinks` toggle |
| **3** | **Skilling Jewellery Break Alerts** (*Binding necklace, Chemistry, Ring of forging, Celestial ring, Clay*) + **Gem Bag / Herb Sack / Plank Sack Fill Lines** | **Combat & Skilling Vitals** (`combat-vitals-plugin`) | `tictac7x-charges`, `mahogany-homes` | Very High | Low | Reuse existing Dodgy Necklace + Log Basket voice/badge architecture; `AudioPlayer` only (`R01`) |
| **4** | **`Inventory Setups` v1.26.0 `PluginMessage` Bridge (`inventory-setups` namespace)** — one-click import/sync active setup for GE re-buying | **Return Sets** & **Bank Views** | `inventory-setups` (`16f2c0a3`) | High | Low-Med | `EventBus` `PluginMessage` only (`R06` — zero reflection, zero `@PluginDependency`) |
| **5** | **Goals Enhancements (`task-0e75f0d0`):** Stats-tab right-click *"Set Goal"*, Even-Pace Tick + Amber Behind-Pace Bar, Rest-Day-Safe Streaks, 1-Hr Session Micro-Goals & *"Copy Goals from Alt"* | **Combat & Skilling Vitals** (`combat-vitals-plugin`) | `daily-goals`, `goalplanner`, `xp-goalz`, `goal-tracker` | High | Low-Med | `MenuAction.RUNELITE` (`Shift`-gate option), `LoginGate` baseline (`LESSONS.md #8`), `RSProfile` keys (`R20`) |
| **6** | **Right-Click Bank `"Set Item Note"` + Hover Tooltip + `"Protect Unfilled Clue/Annotated Items"` in Alch Tiers** | **Bank Views** (`bank-views-plugin`, extends `task-f5d30e1d`) | `zom-bank-note-plugin`, `emote-clue-items` | High | Low | `MenuAction.RUNELITE` on `Examine`, `gameval.InterfaceID` (`R14`), `RSProfile` storage |
| **7** | **Collision-Free Bank `"Show Worn Items"` Right-Click Submenu** for switching Bank Views / Return Sets + **ZigZag 2-Col Auto-Layout** | **Bank Views** & **Return Sets** (extends `task-01960943`) | `inventory-setups`, `bank-tag-layouts` | High | Low | Uses core `BankTagsPlugin` `LayoutManager`; avoids crowding top-left bank title bar |
| **8** | **Opt-In WikiSync Public Lookup (`Quest Points, Diaries, Combat Achievements`)** on *Compare* button click | **Player Compare** (`player-compare-plugin`) | `wikisync` | High | Low-Med | Solves `README.md:40` *"No quest points"*; `R15` opt-in + warning + repo `User-Agent`, user-triggered only (`R23`) |

### Tier 2 — Strong Differentiators (Medium-High Value · Medium Effort)

| Rank | Feature to Build | Target Plugin / Repo | Inspired By | Value | Effort | Key Compliance / Engineering Guardrail |
|---:|---|---|---|---|---|---|
| **9** | **Additional "Pre-Pot / Bank-Only" Items + Dizana's Quiver & Bolt Pouch + Minimum-Charge Pre-Flight Check** | **Return Sets** (`return-sets-plugin`) | `inventory-setups`, `tictac7x-charges` | High | Medium | `long` GP math (`R19`); read-only charge varbits |
| **10** | **Stats-Tab Cap Lock Indicator + Saved Setup Attack-Option (`Chop`/`Slash`/`Block`) Pure Check** | **Build Guard** (`build-guard-plugin`) | `skills-tab-progress-bars`, `inventory-setups` | High | Low-Med | Passive child `WidgetType.RECTANGLE` beneath tooltips; never resize/move click zones (`R24`) |
| **11** | **Seed Vault + Potion Storage Container Snapshots + Secondary-Ingredient Capping** | **Quest Route**, **Bank Views**, **GIM Utilities** (extends `task-51ab0f29`) | `resourcetracker`, `banked-experience` | High | Medium | Persist per-`RSProfile` via `Filepath` (`R02`, `R20`); mind GIM 200k token budget (`R05`) |
| **12** | **Varlamore Wealthy Citizen Thieving + Shadow Veil / Thrall / Death Charge Expiry Voice Alerts** | **Combat & Skilling Vitals** (`combat-vitals-plugin`) | `varlamore-house-thieving`, `thrall-helper` | Med-High | Medium | Own-player buff timers & skilling NPC state only (`R22` safe); Kokoro Apache-2.0 voice (`R17`) |
| **13** | **Pin-to-Canvas Sticky Checklist / Reminder Card** (edited in Swing sidebar, right-click to hide/tick on canvas) | **Combat & Skilling Vitals** / **Quest Route** | `on-screen-notes`, `daily-goals` | Med-High | Low-Med | Static user text / quest checklist only; `OverlayMenuClicked` (`R24`) |
| **14** | **"Copy Card as PNG to Clipboard"** (Setup card, Player Compare table, Bank Value summary) | **Player Compare**, **Return Sets**, **Bank Views** | `tombs-of-amascut` (Invocation Screenshot) | Med-High | Low-Med | Pure Swing off-screen `BufferedImage` render (reuses `SwingDriver` pattern, never `java.awt.Robot` `R13`!) |
| **15** | **Varlamore & Sailing Jewellery Families** (*Pendant of Ates, Giantsoul, Sailors' amulet*) + **Mixology Paste Value View** | **Bank Views** (`bank-views-plugin`) | `tictac7x-charges`, `mastering-mixology` | Med-High | Low-Med | Static item ID tables in `src/main/resources/` (`R04`, `R05`) |

### Tier 3 — Opportunistic / Post-Split Enhancements

* **Group Notes / Item Reservations in Group Storage** (**GIM Utilities** — build **only after** `task-1cab111b` brings GIM well below 190k tokens; inspired by *Rich Text Notes* & *Bank Notes*).
* **Local Zero-HTTP Party Star Callout** (**GIM Utilities** — broadcast `GameObjectSpawned` crashed star tier/world to GIM Party; 0 external HTTP calls).
* **Sailing Cargo Hold & Trimmable Sail Badge** (**Combat & Skilling Vitals** — inspired by *Sailing* `#3`).
* **Wilderness Skiller Presence Flash** (**Combat & Skilling Vitals** — inspired by *Wilderness Player Alarm* `#19`, strictly undifferentiated presence with zero combat-level math per `R23`).

---

## 7. "Deliberately Not Built" Compliance Cuts (`runelite-compliance` Ledger)

Per `runelite-compliance` Step 5, the following popular or frequently user-requested ideas surfaced during this scan are **explicitly rejected** so future tasks never spend tokens building them:

| Tempting Idea Seen in Hub Scan / Issues | Rule Violated | Precedent / PR Evidence | Verdict |
|---|---|---|---|
| **Auto-joining RuneLite Party on login/startup** (top user request on `party-panel/issues`) | **Rule R24** (Party Auto-Join) | [`runelite/plugin-hub#19833`](https://github.com/runelite/plugin-hub/pull/19833) (*Party Smarty* closed: *"Auto joining parties is a rejected feature"*) [3] | **`forbidden`** |
| **Double-click star row to auto-hop worlds via `client.hopToWorld(world)`** (used in legacy `star-calling-assist`) | **Rule R24** & Automatic Review Gate | [`runelite/plugin-hub#18453`](https://github.com/runelite/plugin-hub/pull/18453) (forces full manual maintainer review, disqualifying `reviewbot`) [3] | **Cut** (route via `Shortest Path` + native world switcher instead) |
| **Supporter perks, extra cloud sync slots, or donor badge on Donate button** | **Rule R25** (Paid Services) | [`#19415`](https://github.com/runelite/plugin-hub/pull/19415) & [`#19621`](https://github.com/runelite/plugin-hub/pull/19621) (*"if you have any features locked behind a paywall the plugin will not be accepted"*) [3] | **`forbidden`** |
| **Nearby-player gear GP risk, combat stat scouting, or attackable-level Wilderness alarm** (combining `equipment-inspector` + `wilderness-player-alarm` + `player-compare`) | **Rule R23** (PvP Target Scouting & Level Indicators) | `forbidden-features.md:57-61` (*No PvP loot drop previews, no PvP target scouting, no level-based PvP indicators*) [4] | **`forbidden`** |
| **Boss/Raid attack counters, prayer prompts, projectile markers, or Fractured Archive / ToA / Gauntlet combat helpers** (`tombs-of-amascut`, `cox-additions`, `the-gauntlet`) | **Rule R22** (Boss & Combat Blanket Policy) | `forbidden-features.md:36-50`; [`#19238`](https://github.com/runelite/plugin-hub/pull/19238) (*"not currently accepting anything related to TFA"*) [3][4] | **`forbidden`** |
| **Construction or Blackjacking menu entry swaps** (requested around `hotkeyable-menu-swaps` & `mahogany-homes`) | **Rule R24** (Menu Restrictions) | `forbidden-features.md:67-68` (*No menu modifications for Construction / Blackjacking*) [4] | **`forbidden`** |
| **`@PluginDependency(GoalPlannerPlugin.class)` or `Class.forName` cross-plugin calls** (`goalplanner` `API.md` suggestion) | **Rule R06 & R18** (Reflection & `build=standard` isolation) | [`#19918`](https://github.com/runelite/plugin-hub/pull/19918), [`#20501`](https://github.com/runelite/plugin-hub/pull/20501); `PluginClassLoader` isolation [3][31] | **`forbidden` / unbuildable on Hub** (use `PluginMessage`) |
| **"Show Notes / Screenshots Folder" button calling `Desktop.open` or `LinkBrowser.open`** (`rich-text-notes` legacy pattern) | **Rule R07** (Process Execution) | [`#18722`](https://github.com/runelite/plugin-hub/pull/18722), [`#18437`](https://github.com/runelite/plugin-hub/pull/18437) (*"Remove any use of java.awt.Desktop, LinkBrowser.open()"*) [3] | **`forbidden`** (display selectable path text instead) |

---

## 8. Adversarial & Compliance Verification Plan for Follow-Up Implementation Tasks

Any implementation task spawned from Section 6 must pass these adversarial checks **first**:

1. **Star Miners Feed Gate & Network Safety (for Tier 1 #1):**
   * With `useStarMinersFeed == false` (default) or `authorizationKey` blank, assert **zero** calls reach `OkHttpClient.newCall(...)` on startup, login, panel open, or `!stars`.
   * Simulate `HTTP 401`, `403`, `429`, `500`, malformed JSON, oversized `>64 KiB` body, future/stale `calledAt` timestamps, and rapid `!stars` spam within the 45s cooldown window — assert single in-flight call, 45s cooldown enforcement, `Response.close()`, and clean Swing/chat error message with zero uncaught exceptions.
   * Run `scripts/preflight.sh` + `HubRulesTest` to prove zero `java.nio.charset.StandardCharsets`, zero `client.hopToWorld`, zero `Desktop.browse`, exact `@ConfigItem(warning = ...)`, and custom repo `User-Agent`.
2. **Support / Donate Panel Gate (for Tier 1 #2):**
   * Headless `SwingDriver` UI test verifying `Guide`, `Suggest`, and `Donate` invoke `LinkBrowser.browse(...)` with exact HTTPS URLs, `Donate` hides cleanly when URL is unconfigured or `hideSupportLinks = true`, and dismissing the release-notes card writes `seenVersion` so it does not reappear on subsequent startups.
3. **Token Budget & Perf Gate (`R05`, `R21`):**
   * `python3 tools/tokens.py --check` stays `<190,000` tokens (`<200,000` hard cap); all static item/star coordinate tables live in `src/main/resources/` loaded once via `getResourceAsStream`.

---

## 9. Sources

1. RuneLite Plugin Hub current client pin (`1.13.7`): <https://raw.githubusercontent.com/runelite/plugin-hub/master/runelite.version>
2. RuneLite Plugin Hub live active install counts JSON (`runelite-1.13.7`, retrieved 2026-11-18): <https://api.runelite.net/runelite-1.13.7/pluginhub>
3. Local authoritative Hub rules ledger: [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md) (citing `runelite/plugin-hub`, `runelite/plugin-hub-tooling`, `runelite/example-plugin/blob/master/AGENTS.md`, and 53 Hub PRs including `#16922`, `#18453`, `#19415`, `#19621`, `#19833`, `#19918`, `#20018`, `#20149`, `#20537`, `#20795`).
4. RuneLite Wiki — *Rejected or Rolled-Back Features*: <https://github.com/runelite/runelite/wiki/Rejected-or-Rolled-Back-Features>
5. Jagex — *Third-Party Client Guidelines*: <https://secure.runescape.com/m=news/third-party-client-guidelines?oldschool=1>
6. **Star Calling Assist (`Star Miners`)** — Hub manifest <https://raw.githubusercontent.com/runelite/plugin-hub/master/plugins/star-calling-assist> and source repo <https://github.com/zodaz/star-calling-assist/tree/dd42ca20d1e0c97495b580439f9ac2b35dfbabd8> (`StarCallingAssistPlugin.java`, `StarCallingAssistConfig.java`, `CallSender.java`, `Star.java`, `sidepanel/SidePanel.java`, `sidepanel/InfoPanel.java`, `sidepanel/StarData.java`).
7. **Shooting Stars Commands** (2026 Hub-accepted Star Miners API consumer precedent) — Hub manifest <https://raw.githubusercontent.com/runelite/plugin-hub/master/plugins/shooting-stars-commands> and source repo <https://github.com/Joonas8s/shooting-stars-commands/tree/9b2fc0ad4e9ee198ac3db425d5498d0789e4fe3f> (`ShootingStarsPlugin.java`, `ShootingStarsConfig.java`, `StarService.java`, `README.md`).
8. **Star Miners Live Web Map & Unauthenticated `data2` Feed**: <https://map.starminers.site/>, <https://map.starminers.site/Polygons.js>, and <https://map.starminers.site/data2>.
9. **Inventory Setups** — Hub manifest <https://raw.githubusercontent.com/runelite/plugin-hub/master/plugins/inventory-setups> and source repo <https://github.com/dillydill123/inventory-setups/tree/16f2c0a319672c2e19738276a17de63aea7216fa> (`InventorySetupsUpdateNewsPanel.java`, `InventorySetupsPluginPanel.java`, `InventorySetupsPlugin.java`, `README.md`).
10. **Inventory Setups v1.26.0 Hub PR**: <https://github.com/runelite/plugin-hub/pull/16922>
11. **Daily Goals**: <https://github.com/Ing-en/daily-goals/tree/ac54e28be822e9f37eaadecaf7ad808122de022b> (`README.md`, `LICENSE`, `runelite-plugin.properties`).
12. **Goal Planner**: <https://github.com/AKAddons/runelite-goal-planner/tree/8e1e489d25455da54a1d32e1fbf43e100e6c6b09> (`README.md`, `LICENSE`, `runelite-plugin.properties`).
13. **Bank Notes (`zom-bank-note-plugin`)**: <https://github.com/JZomDev/zom-external-plugins/tree/96241cfe2c654711629a2c934afe83621b1ded65> (`BankNotesPlugin.java`, `README.md`, `LICENSE`).
14. **Emote Clue Items**: <https://github.com/larsvansoest/emote-clue-items/tree/2ab1220cbccba512c2f6744b217c266524e70be9> (`README.md`, `LICENSE`).
15. **On-Screen Notes**: <https://github.com/raiyni/example-plugin/tree/afb6f4e1aef63d089317daa8872bb27dc8267637> (`OnScreenNotesPlugin.java`, `OnScreenNotesConfig.java`, `README.md`, `LICENSE`).
16. **Spell Reminder (`thrall-helper`)**: <https://github.com/PortAGuy/thrall-helper/tree/758de245793d09ea3c765b70a3c3e0dfbe9852e3>
17. **Item Charges Improved (`tictac7x-charges`)**: <https://github.com/TicTac7x/runelite-plugins/tree/28dd9cc5f6807faf602c4cb2e67b41a47057de4b>
18. Local lessons ledger: [`LESSONS.md`](../../LESSONS.md)
19. Third-party tracker comparison (`osrsportal` 401 vs `map.starminers.site` open): <https://github.com/SpencerReyka/personal-site/pull/1> & <https://github.com/ashtongraves/star-miners-plugin/issues/5>
20. Reldo Shooting Stars mirror (60s polling cadence): <https://reldo.org/shooting-stars/>
21. **Star Miners GDPR Privacy Policy**: <https://public.starminers.site/privacypolicy>
22. Star Calling Assist Shortest Path issue (`#27`): <https://github.com/zodaz/star-calling-assist/issues/27>
23. **Quest Helper (`#1`)**: <https://github.com/Zoinkwiz/quest-helper/tree/02315c942aa4aa27f66ab7e01c4406c6f7093113>
24. **117 HD (`#2`)**: <https://github.com/117HD/RLHD/tree/f5be256078b5e398089aa73e48116c7f95dc329f>
25. **Sailing (`#3`)**: <https://github.com/LlemonDuck/sailing/tree/850814f1a33b403d18169faf511ec46ab3c5fa5a>
26. **Tombs of Amascut (`#6`)**: <https://github.com/LlemonDuck/tombs-of-amascut/tree/831c39b9d60f40965d221fe5ac6b4d19d61c97f4>
27. **Tile Packs (`#4`)**: <https://github.com/TrevorMDev/tile-packs/tree/2af4aee99b5b05b10fb21e8e2d64f0a3dda8432d>
28. **Rich Text Notes**: <https://github.com/lgwood/rich-text-notes/tree/9d547d95e89eca151d741e14fcd7960f349610a7>
29. Rich Text Notes horizontal scroll issue (`#14`): <https://github.com/lgwood/rich-text-notes/issues/14>
30. **Resource Tracker**: <https://github.com/Ludwilton/resourcetracker/tree/5a9d7e6c6ea058a7d271f0e6f0e9cb50c3781be7>
31. Goal Planner `API.md`: <https://github.com/AKAddons/runelite-goal-planner/blob/8e1e489d25455da54a1d32e1fbf43e100e6c6b09/API.md>
32. **Goal Tracker (`rl-goal-tracker`)**: <https://github.com/Darkforge317/rl-goal-tracker/tree/cd1320f0aef7398fd87b3ae974726fd5a5306dd2>
33. `r/2007scape` community discussions on Goal Tracker / Star Miners auth keys: <https://www.reddit.com/r/2007scape/comments/1la1vsy/have_a_question_about_the_game_or_the_subreddit/>
34. **XP Goalz**: <https://github.com/hybridbrizz/Xp-Goals/tree/e9f644c346eab3ce3a038337ac8ccbee5502f1bf>
35. Inventory Setups profile data loss issue (`#116`): <https://github.com/dillydill123/inventory-setups/issues/116>
36. Inventory Setups manual setup selection issue (`#427`): <https://github.com/dillydill123/inventory-setups/issues/427>
37. Star Calling Assist disappearing call horn issue (`#26`): <https://github.com/zodaz/star-calling-assist/issues/26>
38. Star Calling Assist `!stars` PR (`#30`): <https://github.com/zodaz/star-calling-assist/pull/30>
39. Emote Clue Items issues (`#5`, `#34`, `#115`, `#138`, `#139`): <https://github.com/larsvansoest/emote-clue-items/issues>
40. **Guardians of the Rift Helper (`#5`)**: <https://github.com/DatBear/Guardians-of-the-Rift-Helper/tree/cdee9d0d5cf9aa7782bfe8f5c36c20a2b127d11c>
41. **WikiSync (`#7`)**: <https://github.com/weirdgloop/WikiSync/tree/1ff4ea0653395b552844d658d3668815d82e0a79>
42. **Better NPC Highlight (`#8`)**: <https://github.com/riktenx/better-npc-highlight/tree/a6d940ef3431902f808229c235e3a0ceb353d65f>
43. **The Gauntlet (`#9`)**: <https://github.com/LlemonDuck/the-gauntlet/tree/bf0246abf6dc04ce5541264c10e663536f9864c2>
44. **Zulrah Plugin (`#10`)**: <https://github.com/while-loop/runelite-plugins/tree/d1d24f0a3dbab15a7f0f6fcae1ad9f0c2e6186f4>
45. **Mahogany Homes (`#11`)**: <https://github.com/TheStonedTurtle/Mahogany-Homes/tree/7ec419eed23dbd8f3970c40bbe0b03d5b951a0dd>
46. **Tempoross (`#12`)**: <https://github.com/nmlynch94/runelite-external-plugins/tree/96ddee1178127c982fd94d59fbc6fdc56ab6a308>
47. **Hub Party Panel (`#13`)**: <https://github.com/TheStonedTurtle/party-panel/tree/056b0cf7d9d8b338f9b7cb5efc15a1e4606962df>
48. **Easy Giants' Foundry (`#14`)**: <https://github.com/Toofifty/easy-giantsfoundry/tree/9324c7f55cba4c0fc5245a7bc85f3db521a8cceb>
49. **Banked Experience (`#15`)**: <https://github.com/TheStonedTurtle/banked-experience/tree/983d5e04220507f3fb63f76ff0b7f83d0ed32e96>
50. **Mastering Mixology (`#16`)**: <https://github.com/hex-agon/mastering-mixology/tree/10f4ceda7fb044f006d0aecc449afcf2339acfa0>
51. **Rogues' Den (`#17`)**: <https://github.com/nightfirecat/plugin-hub-plugins/tree/3ece9e0401f5ebac9da2762015449d5e68bb0bfc>
52. **Bank Tag Layouts (`#18`)**: <https://github.com/geheur/bank-tag-custom-layouts/tree/d26417d9c6b47f74cdbb685241987ddfd56a7706>
53. **Wilderness Player Alarm (`#19`)**: <https://github.com/adhansen/plugin-repo/tree/cbddd45029e84197c9d485b140d2a16af77cdef2>
54. **Port Tasks (`#20`)**: <https://github.com/coopermor/port-tasks/tree/0e13530c77b8c599db9d880330022920759d74c1>
55. **Hunter Rumours (`#21`)**: <https://github.com/geel9/runelite-hunter-rumours/tree/e457974c1ccc7cc64cceed2caddc08c5aac32a43>
56. **Fight Cave Waves (`#22`)**: <https://github.com/nightfirecat/plugin-hub-plugins/tree/07d00f695ddf26801e7e989471d404c98770c3a2>
57. **Skills Progress (`#24`)**: <https://github.com/m0bilebtw/skills-tab-progress-bars/tree/c421ff74691c8ccbe35f99e602a32cd94614afbe>
58. **Totem Fletching (`#25`)**: <https://github.com/TheRealGuru/totem-fletching/tree/7c3b416a34bc57ef1d32d737acd0059818c0727a>
59. **Shortest Path (`#26`)**: <https://github.com/Skretzo/shortest-path/tree/497a5f56f964b45b5625987a6fcc1139f86c5864>
60. **Fight Caves Spawn Predictor (`#27`)**: <https://github.com/damencs/spawn-predictor/tree/8c5a34d4c88407cda7a6c60d8014018163d97974>
61. **Equipment Inspector (`#28`)**: <https://github.com/botanicvelious/Equipment-Inspector/tree/c6ca872aab8b2138aa4f7bc257c9f8b0e322f88f>
62. **Radius Markers (`#29`)**: <https://github.com/Skretzo/runelite-plugins/tree/02effd4f76fbe8e773da1c604b45bc0be7c9f636>
63. **Customizable XP drops (`#30`)**: <https://github.com/l2-/template-plugin/tree/433cc8502a017bc05bf7805d43d0e62071505dcc>
64. **Barrows Doors Highlighter (`#31`)**: <https://github.com/hansjm10/Barrows-Door-Highlighter/tree/a07574bbfc18be74f76d25e5b194048026fd54b2>
65. **House Thieving Varlamore (`#32`)**: <https://github.com/sololegends/runelite-varlamore-house-thieving/tree/ed8c58e1e9dbc73508187c1d88000c61115aee6e>
66. **Wilderness Lines (`#33`)**: <https://github.com/Nightfirecat/plugin-hub-plugins/tree/c4e74185928dcf6d4f024b2e51a6b7ca5653fb72>
67. **Visual Metronome (`#34`)**: <https://github.com/vincent0955/Visual-metronome/tree/f2226279d210c1765e876b51f5e1159921695a46>
68. **Custom Menu Swaps (`#35`)**: <https://github.com/geheur/More-menu-entry-swaps/tree/69c163a4744f719dce160562cafaf42ee1eb5f62>
69. **CoX Timers & Additions (`#36`)**: <https://github.com/dey0/pluginhub-plugins/tree/48a8c0a1ecbc40541e2e83d9f8793bf5640a63f5>
70. **Barracuda Trials Pathfinder (`#38`)**: <https://github.com/NathanVegetable/barracuda-trial/tree/561fe718dbf479513da6a7e76003644874526464>
71. **Kitten Tracker (`#39`)**: <https://github.com/pieterjanbuntinx/kitten-tracker/tree/7a3bc3f6c3e2cb64fe6a40fef4328ba907bcb168>
72. **Loot Lookup (`#41`)**: <https://github.com/donth77/loot-lookup-plugin/tree/58812e18d0f955d597c4894ece0ae23aff1a3a74>
