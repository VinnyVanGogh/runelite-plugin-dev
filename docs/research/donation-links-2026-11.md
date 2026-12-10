# GitHub Sponsors & Donation Links in RuneLite Plugin Hub Plugins (2026-11)

**Date:** 2026-11-20  
**Task:** `task-387c6e3c` (`RUNELITE-503`)  
**Target Sponsor URL:** `https://github.com/sponsors/VinnyVanGogh`  
**Builds On:** `RUNELITE-360` (`task-69784206`), `RUNELITE-366` (`task-e23f36ae`), `RUNELITE-500` (`task-91a0a490`), `RUNELITE-217` (`task-cadd4adb` / [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md))

---

## 1. Executive Summary & Verdicts at a Glance

**Short answer: Yes.** Our RuneLite Plugin Hub plugins may link to the Board's personal GitHub Sponsors page (`https://github.com/sponsors/VinnyVanGogh`) across **`.github/FUNDING.yml`**, **`README.md`**, and **a quiet, user-clicked `Support` link in each plugin's `PluginPanel` sidebar** via `LinkBrowser.browse(...)` [1][2][3][4][5][6].

Both the **RuneLite base client itself** (`InfoPanel.java` `"Become a patron"` → `https://www.patreon.com/runelite`) [4][5] and top accepted Plugin Hub plugins — including **`#1 Quest Helper`** (542,800 installs) [7], **`#3 Sailing`** by RuneLite maintainer `LlemonDuck` (364,566 installs) [8], **`#23 Inventory Setups` v1.26.0** (213,341 installs, Hub PR `#16922`) [6][9], **`#90 Emote Clue Items`** (67,326 installs) [10], **`Watchdog`** [11], and **`Dude, Where's My Stuff?`** [12] — ship voluntary creator support links. Lead RuneLite developer Adam (`Adam1210`) has also publicly encouraged players to use Plugin Hub creators' donation links [3].

The **non-negotiable compliance boundary** is RuneLite's **2026-10-14 Paid External Services Rule** (`Rejected-or-Rolled-Back-Features` wiki; Hub Rule `R25`, enforced on PRs `#19414`, `#19415`, and `#19621`) and `#16068` (*RunePerks* ad banner rejection) [2][13][14][15][16]: **100% of plugin and companion features must remain completely free for every user**, with zero paywalls, donor perks, popups, chat nags, or paid ad banners.

### Master Placement Verdict Table

| # | Placement | Verdict | Conditions & Technical Rules | Key Evidence & Precedent |
|---|---|---|---|---|
| **1** | **Repo-level `.github/FUNDING.yml`** (`github: VinnyVanGogh`) | **Allowed** *(with pre-flight setup)* | Must reside on default branch (`main`) with **Sponsorships** ticked in GitHub repo settings and `https://github.com/sponsors/VinnyVanGogh` live (`HTTP 200`) [1]. Ignored by Hub `build=standard` packager and passes `scripts/preflight.sh` [17][18]. Can also be set account-wide via `VinnyVanGogh/.github` [1]. | GitHub Docs (`FUNDING.yml`) [1]; `#1 Quest Helper` (`Zoinkwiz/quest-helper/.github/FUNDING.yml`) [7]. |
| **2** | **`README.md` badge / link** (renders on GitHub & `runelite.net/plugin-hub/show/<slug>`) | **Allowed with conditions** | Place a short, optional `## Support` section near the bottom of `README.md`; keep total `README.md` ≤ 120 lines (`preflight.sh` warn threshold) [18]; use standard Markdown links or HTTPS `img.shields.io` static badge (no raw HTML scripts) [19]; **never** hijack `support=` in `runelite-plugin.properties` [20][21]. | `Adam1210` statement [3]; `#3 Sailing` (`LlemonDuck`) [8]; `#1 Quest Helper` [7]; `#23 Inventory Setups` [6]; `#90 Emote Clue Items` [10]. |
| **3a** | **In-plugin sidebar (`PluginPanel` footer `SupportBar` + `NavigationButton` popup)** | **Allowed with conditions** | Open URL **only** on explicit user click via `net.runelite.client.util.LinkBrowser.browse(...)` (`R07`; **never** `Desktop.browse` or `LinkBrowser.open`) [2][17]; zero `OkHttpClient` calls (no `R15` IP warning required) [17]; non-intrusive footer (`≤ 26 px` tall in `225 px` sidebar); hide when URL is blank or `hideSupportLinks` is `true`; all 7/7 owned plugins already have a `PluginPanel` [22]. | Base client `InfoPanel.java` (`"Become a patron"`) [4][5]; `Inventory Setups` v1.26.0 (`InventorySetupsUpdateNewsPanel.java:27-136`, PR `#16922`) [6][9]. |
| **3b** | **In-plugin settings (`ConfigPanel` / `@ConfigItem`)** | **Allowed with conditions** *(toggle only, no fake link checkbox)* | RuneLite's `ConfigPanel` has **no** hyperlink or `JButton` `@ConfigItem` widget [23], and modifying core `ConfigPanel` UI is banned [2]. **Do not** use a fake `boolean` checkbox that auto-opens a payment browser tab on click. Instead, place `boolean hideSupportLinks()` (`default false`) inside `@ConfigSection(name = "Support")` alongside `RUNELITE-500`'s `reportBug` [24]. | `ConfigPanel.java` supported types [23]; `InventorySetupsConfig` `hideHelpButton` (`InventorySetupsPluginPanel.java:649`) [6]. |
| **4** | **Stronger mechanisms** (nags, startup/login popups, chat-box asks, ad banners, locked features, donor tiers/perks) | **Not Allowed (`forbidden`)** | Automatic PR rejection or closure. Zero features, presets, sync quotas, or companion web tools may check sponsor status; zero unprompted `JOptionPane`/`JFrame` modals (`#18675`), auto-launched URLs, ad overlays (`#16068`), or `UpdateNotes` chat lines asking for money [2][13][14][15][16][17]. | RuneLite Wiki (`2026-10-14` paid-services ban) [2]; Hub PRs `#16068` [16], `#19414` [13], `#19415` [14], `#19621` [15]; Jagex Fan Content Policy [25]. |

---

## 2. Research Phase: Existing Work, Portfolio Code Map & Verified Assumptions

### 2.1 Existing StayPoint Work Built Upon (Anti-Duplication)

1. **`RUNELITE-217` (`task-cadd4adb`, merged PR `#2`, `2026-11-16`):** Authored [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md) (`R01`–`R26`), documenting `Rule R07` (`LinkBrowser.browse` vs `Desktop.browse`), `Rule R15` (third-party `OkHttpClient` IP warnings), and `Rule R25` (no paid/paywalled companion services, citing `#19415` and `#19621`) [17].
2. **`RUNELITE-360` (`task-69784206`, `in_review`, `2026-11-19`, commit `4c6328e`):** Audited 51 Plugin Hub plugins (`runelite-1.13.7`) and verified `dillydill123/inventory-setups` @ `16f2c0a3` (`InventorySetupsUpdateNewsPanel.java:27-136`) as an accepted `build=standard` in-panel `Donate` precedent (`runelite/plugin-hub#16922`) [6][9][26].
3. **`RUNELITE-366` (`task-e23f36ae`, `todo`, created `2026-11-19`):** Follow-up build task proposing `template/modules/panel` (`SupportBar` with `Guide` / `Suggest / Bug` / `Donate` + optional `ReleaseNotesCard`) and `LESSONS.md` Row 4 updates. Evaluated in **Section 5** below.
4. **`RUNELITE-500` (`task-91a0a490`, local commit `379cdfd`, `2026-11-20`):** Drafted `template/modules/report-bug`, introducing `@ConfigSection(name = "Support", position = 99, closedByDefault = true) String supportSection = "support"` and `openBugReport(tab)` opening our Discord `#bug-reports` (`https://discord.gg/5kGk7aRDN8`) via `LinkBrowser.browse` [24]. Coordinated in **Section 5** so `SupportBar` and `report-bug` share one unified `Support` surface.

### 2.2 Code Map (`runelite-plugin-dev` & All 7 Owned Plugins)

Direct inspection of `runelite-plugin-dev` and `~/Documents/dev/runelite_plugins/10-plugins-owned/` confirms **all 7 owned plugins already register a `ClientToolbar` `NavigationButton` + `PluginPanel` sidebar** [22]:

| Repo / Path | Relevant Files & Lines | Current Sidebar / Config / Update-Note State |
|---|---|---|
| `runelite-plugin-dev` (Template & Preflight) | [`scripts/preflight.sh:117-122, 189-198, 232-255`](../../scripts/preflight.sh)<br>[`template/core/.gitignore:14-19`](../../template/core/.gitignore)<br>[`template/core/README.md:1-32`](../../template/core/README.md)<br>[`template/core/src/test/java/__PKGPATH__/HubRulesTest.java:42-60`](../../template/core/src/test/java/__PKGPATH__/HubRulesTest.java) | Fails on `java.awt.Desktop` (`:117`), warns if `README.md > 120` lines (`:253`), blocks agent files (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `.staypoint/`), and allows `.github/*` (e.g., `template/core/.github/workflows/build.yml`). |
| `runelite-plugin-dev` (`staypoint/task-91a0a490`) | `379cdfd:template/modules/report-bug/inject/config.java:1-20`<br>`379cdfd:template/modules/report-bug/MODULE.md:1-48` | Defines `supportSection = "support"` (`position = 99`, `closedByDefault = true`) and `openBugReport(tab)` → `https://discord.gg/5kGk7aRDN8` [24]. |
| **Combat & Skilling Vitals** (`combat-vitals-plugin`) | `CombatVitalsPlugin.java:105-106, 123-141`<br>`README.md:1-463` | Live on Hub (`#15924`, `#20465`, `#20795`). Has `NavigationButton` + `PluginPanel` and `CombatVitalsConfig`. Note: `README.md` is currently 463 lines (see Rollout Checklist note). |
| **GIM Utilities** (`group-ironman-plugin`) | `GroupIronmanPlugin.java:41-42, 65-74, 137-139` | Hub PR `#20149` (~198k tokens — near `200k` `R05` cap!). Has `GroupIronmanPanel` + `NavigationButton` + `GroupIronmanConfig`. Keep Java additions minimal (`<500` tokens). |
| **Quest Route** (`questpath-plugin`) | `QuestpathPlugin.java:104-105, 117-127` | Pre-Hub. Has `QuestpathPanel` + `NavigationButton`. **Note (`:117`):** Currently has **no `*Config` class** (`"There is no config class yet"`). |
| **Player Compare** (`player-compare-plugin`) | `PlayerComparePlugin.java:32-33, 46-53, 86-87, 115-123` | Pre-Hub. Has `PlayerComparePanel` + `NavigationButton` + `PlayerCompareConfig`. |
| **Bank Views** (`bank-views-plugin`) | `BankViewsPlugin.java:64-65, 86-93, 132` | Pre-Hub. Has `NavigationButton` + `PluginPanel`, `BankViewsConfig`, and chat `UpdateNotes` (`startedLoggedIn`). |
| **Return Sets** (`return-sets-plugin`) | `ReturnSetsPlugin.java:39-40, 48-53, 100-101, 131-150` | Pre-Hub. Has `ReturnSetsPanel` + `NavigationButton` + `ReturnSetsConfig`. |
| **Build Guard** (`build-guard-plugin`) | `BuildGuardPlugin.java:55-56, 75-80, 116-117, 146-150`<br>`UpdateNotes.java:24-103` | Pre-Hub. Has `BuildGuardPartyPanel` + `NavigationButton`, `BuildGuardConfig`, and chat `UpdateNotes` (`VERSION = "0.1.0"`). |

### 2.3 Verified Assumptions

| # | Assumption Checked | How Checked | Result |
|---|---|---|---|
| **A1** | `https://github.com/sponsors/VinnyVanGogh` is already active and publicly reachable. | Queried public index for `github.com/sponsors/VinnyVanGogh` (`2026-11-20`). | **Unverified / Not yet indexed publicly.** Rollout must verify `curl -sI https://github.com/sponsors/VinnyVanGogh` returns `HTTP 200` (and GitHub GraphQL `hasSponsorsListing: true`) before enabling the button, relying on `SupportBar`'s blank-URL auto-hide guard until live. |
| **A2** | `.github/FUNDING.yml` might fail `build=standard` packaging or `scripts/preflight.sh`. | Checked `plugin-hub-tooling` `standard-build.gradle` (`hub-rules.md:19-21`), `scripts/preflight.sh:223-237`, and `template/core/.gitignore`. | **Verified safe.** `build=standard` compiles only `src/main/java`, `src/main/resources`, and `lombok.config`; `preflight.sh` allows `.github/*`. |
| **A3** | `runelite-plugin.properties` `support=` is an appropriate place for a sponsor URL. | Checked `ExternalPluginManifest.getSupport()` Javadoc and `runelite/plugin-hub` `README.md` / `Information-about-the-Plugin-Hub` wiki [20][21]. | **Refuted.** `support=` drives the *"Report an issue"* / `?` feedback button (`"the URL you want players to use to leave feedback for your plugin; by default this links to your repository"`). Setting it to GitHub Sponsors breaks issue reporting. |
| **A4** | RuneLite's `ConfigPanel` can render a clickable `"Support development"` link via `@ConfigItem`. | Checked `ConfigPanel.java` `@ConfigItem` widget bindings (`boolean`, `int`, `String`, `Color`, `Enum`, `Keybind`, `Dimension`) [23]. | **Refuted.** `ConfigPanel` has no hyperlink or `JButton` item type. Clickable support links belong in `PluginPanel` (`SupportBar`) and `NavigationButton` popup menus, with only `boolean hideSupportLinks()` in `*Config.java`. |
| **A5** | Calling `LinkBrowser.browse("https://github.com/sponsors/...")` triggers `Rule R15` (third-party IP warning). | Checked `example-plugin/AGENTS.md` (`Config` & `API Usage`), `Information-about-the-Plugin-Hub` wiki, and `InventorySetupsPlugin` manifest [6][17][21]. | **Verified safe (no warning needed).** `LinkBrowser.browse` opens the user's local OS browser on click without making any JVM HTTP request (`OkHttpClient`), so neither `@ConfigItem(warning = ...)` nor Hub manifest `warning=` applies. |
| **A6** | Top Hub plugins cited in `RUNELITE-360` (`Sailing`, `Tile Packs`, `Emote Clue Items`) all carry README donation links. | Re-verified each repo's `README.md` individually (`2026-11-20`). | **Refined:** `LlemonDuck/sailing` (`buymeacoffee.com/llemonduck`) [8] and `larsvansoest/emote-clue-items` (PayPal) [10] **do** carry README donation links; `TrevorMDev/tile-packs` does not, so `Tile Packs` is excluded from our precedent citations below. |

---

## 3. Primary-Source Policy & Precedent Analysis (With Dates)

### 3.1 RuneLite Official Guidelines & Review History (`runelite/plugin-hub`, Wiki, `AGENTS.md`)

1. **`runelite/plugin-hub` `README.md` & `Information-about-the-Plugin-Hub` Wiki (current master, checked `2026-11-20`):**
   * States plugins are third-party, reviewed for malicious behavior and Jagex rule compliance (`build.yml` + `RuneLite Plugin Hub Checks` / `reviewbot`) [20][21]. Contains **no prohibition** against voluntary repository funding files, README sponsor links, or `LinkBrowser.browse` creator links.
   * Lead RuneLite developer **Adam (`Adam1210`)** confirmed on `r/2007scape` (`comments/1brpcsb`, 2024, re-cited in 2026 threads):
     > *"You don't need to donate if you don't want to! The project is free. But the donations are appreciated... Plugin hub plugins sometimes will put a link to donate on their plugin page, if you have a favorite plugin maybe consider showing them some support too. https://runelite.net/plugin-hub."* [3]
2. **RuneLite Base-Client Precedent — `InfoPanel.java` (`runelite/runelite` master, checked `2026-11-20`):**
   * RuneLite's own built-in `InfoPanel` (`runelite-client/src/main/java/net/runelite/client/plugins/info/InfoPanel.java` + `runelite.properties` `runelite.patreon.link=https://www.patreon.com/runelite`) renders a **`"Become a patron"`** row alongside `"Report an issue"`, `"Talk to us on Discord"`, and `"Open the RuneLite Wiki"`, invoking `LinkBrowser.browse(...)` on click [4][5]. Under `runelite-compliance`, base-client behavior is the highest precedent tier.
3. **RuneLite Wiki — `Rejected-or-Rolled-Back-Features` (Paid External Services Ban added `2026-10-14`, checked `2026-11-20`):**
   * Following October 2026 `r/2007scape` backlash over plugins paywalling companion features (notably *OSRS Tracker* charging `$3.99/mo` after 5 free video uploads, plus freemium GE flipping companions) [27], RuneLite added this explicit rule on **`2026-10-14`**:
     > **"Plugins which interface with paid external services.** New plugins as of 10/14/2026 that have significant functionality locked behind paid external services are prohibited. This is enforced at our own discretion, with some exceptions for common services like Spotify, etc." [2]
   * Also lists under forbidden functions:
     > *"Forbidden functions and classes: `Desktop.open` or `LinkBrowser.open`, `Desktop.browse` (`LinkBrowser.browse` is allowed)"* [2]
   * And under core UI restrictions: *"Plugins that manipulate the core RuneLite UI"* [2].
4. **`runelite/example-plugin` `AGENTS.md` (current master, checked `2026-11-20`):**
   * Explicitly mandates: *"Use `LinkBrowser` to open URLs, not `java.awt.Desktop`"* [17][28].
5. **`runelite/plugin-hub` Pull Request Review History (Merged vs Rejected/Blocked PRs):**
   * **Merged (`#16922`) — `Inventory Setups` v1.26.0 (`dillydill123/inventory-setups` @ `16f2c0a3`):** Migrated to `build=standard` and shipped `InventorySetupsUpdateNewsPanel.java` containing `JButton("Donate")` → `LinkBrowser.browse("https://www.buymeacoffee.com/dillydill123")`. Merged cleanly and active on 213,341 installs [6][9].
   * **Closed / Rejected (`#16068`) — `RunePerks` (`maxisley/runeperks` @ `f1ddf6c5`, 2026):** Proposed *"a small, optional sponsor banner to RuneLite"* rotating paid sponsor messages and sharing ad revenue. **Closed without merge** — third-party ad placements and sponsor banners inside RuneLite are not accepted [16].
   * **Closed (`#19414`) & Blocked (`#19415`) — `Varrock: GE Flipping Companion` (`MrKelsier/varrock-runelite-plugin`, Oct–Nov 2026):** `#19414` was closed because its companion website (`varrock.app`) listed cross-device sync and live GE slots as "supporter-only" [13]. Even on resubmission (`#19415`), a maintainer rebuked paid companion models: *"what part of 'we dont accept new plugins with paid services' was not clear to you"* [14][17].
   * **Reviewer Warning (`#19621`) — `AutoFlip` (`OsrsCompanion/autoflip-runelite-plugin` @ `e306b50`, Oct–Nov 2026):** Maintainer explicitly warned: *"Also if you have any features locked behind a paywall the plugin will not be accepted."* [15][17]

### 3.2 Jagex Policies on Monetisation (`Third-Party Client Guidelines`, `Fan Content Policy`, Terms & RWT)

1. **Jagex *Third-Party Client Guidelines* (published `2022-06-01`, enforcement rollout `2022-06-17`, checked `2026-11-20`) & *Macro and Client Features Not Permitted*:**
   * Governs gameplay integrity (banning input automation, boss prayer/attack predictors, PvP scouting, menu/clickzone abuse) and designates RuneLite as an officially recognized free client [29][30]. Contains no ban on open-source authors accepting voluntary out-of-game tips/sponsorships, provided no gameplay rule is broken.
2. **Jagex *Fan Content Policy* & End User Licence Agreement (checked `2026-11-20`):**
   * Requires community creations built around Jagex IP to remain **free for the community to access** — creators may **not** charge fees, sell licenses, or place content behind a paywall or "pay-what-you-want" download gate [25].
   * Explicitly permits creators to receive **voluntary platform support / sponsorships** (analogous to YouTube/Twitch/open-source creator support) so long as access to the work itself is 100% free, non-commercial in distribution, and does not misuse Jagex trademarks or redistribute ripped Jagex audio/assets commercially [25].
3. **Jagex Real-World Trading (RWT) Rules (Critical Boundary):**
   * Accepting **in-game OSRS GP, Bonds, or items** in return for plugin requests, Discord roles, or out-of-game software services constitutes Real-World Trading under Jagex rules and risks account bans. All support must be strictly **voluntary fiat via GitHub Sponsors** with **zero** in-game transactions or perks.

### 3.3 Precedent Plugins Live on the Plugin Hub (4+ Verified Examples)

| Plugin (Rank & Active Installs, `2026-11-18`) | Repo & Inspected Commit | Where It Places Support / Donation Links | Exact Mechanism & Framing |
|---|---|---|---|
| **Inventory Setups** (`#23` · **213,341** installs) | [`dillydill123/inventory-setups`](https://github.com/dillydill123/inventory-setups/tree/16f2c0a319672c2e19738276a17de63aea7216fa) @ `16f2c0a3` (Hub PR `#16922`) [6][9] | **In-plugin `PluginPanel`** (`InventorySetupsUpdateNewsPanel.java:27-136`) + **`README.md`** (`## Donations`) | Version-bump sidebar view (`ConfigManager` key `inventorysetups.version` vs `/version_and_patch_notes/version.txt`) showing `View Guide`, `Make a Suggestion`, and **`Donate`** (*"Want to make a donation? / Click here to buy me a coffee"*) → `LinkBrowser.browse("https://www.buymeacoffee.com/dillydill123")`, plus `Return to Setups` dismiss button and `hideHelpButton` config toggle (`InventorySetupsPluginPanel.java:649`). |
| **Quest Helper** (`#1` · **542,800** installs) | [`Zoinkwiz/quest-helper`](https://github.com/Zoinkwiz/quest-helper/tree/02315c942aa4aa27f66ab7e01c4406c6f7093113) @ `02315c94` [7] | **`.github/FUNDING.yml`** + **`README.md`** (`## Donating`) + **Sidebar header links** (`QuestHelperPanel.java`) | `.github/FUNDING.yml` sets `github: [Zoinkwiz]`, `patreon: zoinkwiz`, and custom PayPal URL; `README.md` states *"If you'd like to donate to help support development, there is a Patreon you can use, or a PayPal for one-off donations"*; top panel bar uses `LinkBrowser.browse(...)` for external community/support icons. |
| **Sailing** (`#3` · **364,566** installs — **authored by RuneLite maintainer `LlemonDuck`**) | [`LlemonDuck/sailing`](https://github.com/LlemonDuck/sailing/tree/850814f1a33b403d18169faf511ec46ab3c5fa5a) @ `850814f1` [8] | **`README.md`** (renders on GitHub & `runelite.net/plugin-hub/show/sailing`) | Buy Me a Coffee badge/link (`https://buymeacoffee.com/llemonduck`) in `README.md`. Direct proof from an active RuneLite maintainer that voluntary creator tip links on Hub pages are welcome. |
| **Emote Clue Items** (`#90` · **67,326** installs) | [`larsvansoest/emote-clue-items`](https://github.com/larsvansoest/emote-clue-items/tree/2ab1220cbccba512c2f6744b217c266524e70be9) @ `2ab1220c` [10] | **`README.md`** | Optional PayPal donation link (*"Buy me a coffee with this PayPal donation link!"*) with 100% free plugin functionality. |
| **Watchdog** & **Dude, Where's My Stuff?** (Popular utility plugins) | [`adamk33n3r/runelite-watchdog`](https://github.com/adamk33n3r/runelite-watchdog) [11] & [`Thource/dude-wheres-my-stuff`](https://github.com/Thource/dude-wheres-my-stuff) [12] | **`README.md` header badges** + **Panel toolbar links** | Link out to `https://ko-fi.com/adamk33n3r` and `https://ko-fi.com/thource` alongside GitHub Issues and Discord invites via `LinkBrowser.browse(...)`. |

### 3.4 GitHub Docs (`FUNDING.yml`) & GitHub Sponsors Additional Terms

1. **GitHub Docs — *Displaying a sponsor button in your repository* (checked `2026-11-20`):**
   * Source: <https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/displaying-a-sponsor-button-in-your-repository> [1].
   * Placing `.github/FUNDING.yml` on the repository's default branch with `github: VinnyVanGogh` displays a **Sponsor** button on the repository header once **Sponsorships** is enabled under *Settings → General → Features* [1].
   * You can also place `FUNDING.yml` in a public **`VinnyVanGogh/.github`** repository to apply the Sponsor button across **all** `VinnyVanGogh` repositories that do not override it [1].
   * GitHub's documented scope restriction: *"Funding links provide a way for open source projects to receive direct financial support from their community. We don't support the use of funding links for other purposes, such as for advertising, or supporting political, community, or charity groups."* [1]
2. **GitHub *Sponsors Additional Terms* & *Acceptable Use Policies* (checked `2026-11-20`):**
   * Sources: <https://docs.github.com/en/site-policy/github-terms/github-sponsors-additional-terms> and <https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies> [31][32].
   * **Game Client Plugin Eligibility:** GitHub Sponsors has **no restriction against open-source plugins or mods that run inside a game client**, provided the software complies with GitHub's Acceptable Use Policies and Section 1.1 (*Acceptable Use*) of the Sponsors Additional Terms — meaning it **must not**:
     1. Infringe third-party intellectual property or software licenses (our plugins are clean-room BSD-2-Clause Java code using RuneLite's public API; zero ripped Jagex assets) [31][32].
     2. Distribute malware, cracks, DRM bypasses, unauthorized cheat/bot engines, or exploits [32] (our plugins pass RuneLite's safety review and Jagex's Third-Party Client Guidelines).
     3. Misrepresent or deceive sponsors about what funds support or what perks are delivered [31].
   * **Crucial Cross-Compliance Rule on GitHub Sponsors Tiers:** On `https://github.com/sponsors/VinnyVanGogh`, **every tier description must state that all RuneLite plugins and features are 100% free for everyone and sponsorship is purely voluntary appreciation** (at most offering a public thank-you or cosmetic Discord role on `VinnyVanGogh RuneLite Plugins` with zero software/gameplay/sync perks). Remember `#19414`: Hub reviewers visit external links and reject plugins whose external pages advertise supporter-only plugin features [13][14]!
   * **Fees & Custody (Section 2):** Stripe holds and disburses funds directly; personal GitHub Sponsors accounts retain 100% of personal-account sponsorships (0% GitHub fee on personal sponsorships; org/credit-card processing fees of 3% + 3% can apply to certain sponsor payment types per Section 2) [31].

---

## 4. Exact Recommended Wording, Placements & Code Shapes

### 4.1 Placement 1 — `.github/FUNDING.yml` (Every Plugin Repo + `VinnyVanGogh/.github`)

Create `.github/FUNDING.yml` on `main` (and in `template/core/.github/FUNDING.yml`):

```yaml
# Sponsor open-source RuneLite plugin development
github: VinnyVanGogh
```

### 4.2 Placement 2 — `README.md` Footer (GitHub + `runelite.net/plugin-hub/show/<slug>`)

Keep `README.md` focused on players first. Place a concise **2-line `## Support` section** right above `## License` at the bottom of `README.md` (no giant banner images; static HTTPS `shields.io` badge optional, plain link always renders cleanly through `runelite.net`'s Markdown sanitizer [19]):

```markdown
## Support

Bugs and ideas: [Discord `#bug-reports`](https://discord.gg/5kGk7aRDN8) or [GitHub Issues](https://github.com/VinnyVanGogh/__SLUG__/issues). Optional support: [GitHub Sponsors](https://github.com/sponsors/VinnyVanGogh) — every feature is always 100% free.
```

> **Do NOT touch `runelite-plugin.properties`:** Keep `support=` **omitted** in `runelite-plugin.properties` so RuneLite's built-in `?` / *"Report an issue"* link continues pointing to the plugin's GitHub repository [20][21].

### 4.3 Placement 3 — In-Plugin Sidebar (`SupportBar` Footer + Config Opt-Out)

1. **Where it sits:** Pinned at the bottom (`BorderLayout.SOUTH`) of each plugin's `PluginPanel` (`≤ 26 px` height, muted `ColorScheme.DARKER_GRAY_COLOR` background, `FontManager.getRunescapeSmallFont()` so all 3 links fit comfortably inside RuneLite's `225 px` sidebar width):
   * **`Guide`** → `LinkBrowser.browse("https://github.com/VinnyVanGogh/<repo>#readme")`
   * **`Bug`** (or **`Report bug`**) → invokes `RUNELITE-500`'s `openBugReport(currentTab)` dialog (which copies redacted diagnostics + opens `https://discord.gg/5kGk7aRDN8`) [24]
   * **`Support`** → `LinkBrowser.browse("https://github.com/sponsors/VinnyVanGogh")`
   * **Exact Tooltip on `Support`:** `"Support development on GitHub Sponsors (optional — opens in browser)"`
2. **Optional `NavigationButton` Right-Click Popup (`NavigationButton.popup`):**
   * Add `"Support development"` → `() -> LinkBrowser.browse(SPONSOR_URL)` to the sidebar icon's right-click popup map (when `!config.hideSupportLinks()` and `!SPONSOR_URL.isEmpty()`).
3. **Settings (`*Config.java`) — Shared `Support` Section with `RUNELITE-500`:**
   * Do **not** add a fake `boolean` checkbox that launches the payment URL. Instead, share `RUNELITE-500`'s `@ConfigSection(name = "Support", position = 99, closedByDefault = true)` and append one genuine setting:
   ```java
   @ConfigItem(
       keyName = "hideSupportLinks",
       name = "Hide support links",
       description = "Hides the Guide and Support development links at the bottom of the sidebar panel",
       section = supportSection,
       position = 10
   )
   default boolean hideSupportLinks()
   {
       return false;
   }
   ```
   *(Note: Visibility defaults to shown — opt-out-free for players who never open settings, instantly hideable for minimalists, and auto-hidden whenever `SPONSOR_URL` is blank.)*

---

## 5. Audit of `RUNELITE-366` (`task-e23f36ae`) & Required Adjustments

We audited `RUNELITE-366` (*"Template: add Support/Donate panel helper (Inventory Setups v1.26.0 pattern) and update LESSONS.md row 4"*) against every finding above and against today's `RUNELITE-500` (`379cdfd`, `report-bug` module) [24].

### What `RUNELITE-366` Already Gets Right (Keep As-Is)
* Uses `net.runelite.client.util.LinkBrowser.browse(url)` exclusively (`Rule R07`), zero `Desktop.browse`, and zero `OkHttpClient` calls (`Rule R15` unaffected).
* Enforces zero paywalled features or donor checks (`Rule R25`: `#19415`, `#19621`).
* Hides the support button automatically when the URL constant is blank or `hideSupportLinks` is `true`.
* Uses `getResourceAsStream` (`Rule R04`) + `ConfigManager` `seenVersion` for optional version-bump release notes, tested headlessly via `SwingDriver` (`LESSONS.md #6`).
* Updates `LESSONS.md` Row 4 (`Shooting Stars Commands` opt-in `R15` precedent) and `MenuVisibility` (`ALWAYS`, `SHIFT_ONLY`, `OFF`).

### Exact 6 Changes Required in `RUNELITE-366` Before / During Implementation

| # | `RUNELITE-366` Current Spec | Required Change to Match Findings & `RUNELITE-500` | Why |
|---|---|---|---|
| **1** | Labels the 3rd button **`Donate`** (*"Donate"* / *"buy me a coffee"*). | Label the compact footer button **`Support`** with tooltip **`"Support development on GitHub Sponsors (optional — opens in browser)"`**, and on `ReleaseNotesCard` use **`"Support development"`** (*"Optional — every feature is free"*). | Matches the Board's GitHub Sponsors choice, fits `225 px` alongside `Guide` + `Report bug`, and avoids commercial/"paywall" reviewer knee-jerk after the `2026-10-14` rule. |
| **2** | Leaves `donationUrl` generic. | Standardize a single shared constant `SPONSOR_URL = "https://github.com/sponsors/VinnyVanGogh"` (kept `""` until pre-flight Step 1 confirms HTTP `200`). | Single source of truth across template and all 7 plugins. |
| **3** | Middle button **`Suggest / Bug`** opens GitHub `/issues`; defines `hideSupportLinks` independently. | Integrate with `RUNELITE-500` (`379cdfd`): middle button **`Report bug`** calls `openBugReport(tab)` (Discord `#bug-reports` `https://discord.gg/5kGk7aRDN8`, falling back to GitHub `/issues` if `report-bug` is not enabled), and place `hideSupportLinks` (`position = 10`) inside `RUNELITE-500`'s **existing `supportSection = "support"` (`position = 99`)**. | Prevents two competing bug-report paths and prevents duplicate `Support` `@ConfigSection`s in `*Config.java`. |
| **4** | Optional `ReleaseNotesCard` on version bump (`seenVersion` vs `/version.txt`). | Apply `BuildGuard`/`BankViews` `UpdateNotes.java:77` fresh-install guard: if `seenVersion` is empty **and** the plugin started while `GameState.LOGGED_IN` (fresh Hub install mid-session), **do not** block the sidebar with a full-screen release/donate interstitial before the player has used the plugin once; also **never** add sponsor links to chat-box `UpdateNotes`. | Respects non-intrusive UX; avoids annoying first-time installers or polluting game chat. |
| **5** | Scoped only to `template/modules/panel` + `LESSONS.md` Row 4. | Also add **`template/core/.github/FUNDING.yml`** (`github: VinnyVanGogh`) and the 2-line **`## Support`** footer in **`template/core/README.md`**, plus verify `scripts/preflight.sh` passes with `.github/FUNDING.yml` tracked. | Covers Placements (1) and (2) automatically for every newly scaffolded plugin. |
| **6** | Cites `#19415` and `#19621` for `Rule R25`. | Also add the verbatim **`2026-10-14` `Rejected-or-Rolled-Back-Features` paid-services rule** + `#16068` (*RunePerks*) + the **`support=` manifest trap** to `skills/runelite-compliance/references/forbidden-features.md` and `LESSONS.md`. | Keeps our local compliance rules synced with RuneLite's `2026-10-14` wiki update (`CLAUDE.md` template-lessons rule). |

---

## 6. Risks, Threat Model & Adversarial Verification Plan

### 6.1 Risks & Mitigations

* **Risk 1 — Unactivated GitHub Sponsors URL (`HTTP 404`):** Shipping `https://github.com/sponsors/VinnyVanGogh` before GitHub approves/publishes the Sponsors profile sends players and Hub reviewers to a `404` page. *Mitigation:* Gate URL population on `curl -sI https://github.com/sponsors/VinnyVanGogh` returning `HTTP 200`; keep `SPONSOR_URL = ""` (`Support` button hidden) until verified live.
* **Risk 2 — GitHub Sponsors Tier Copy Triggering `R25` (`#19414` Trap):** Offering "early plugin builds", "extra GIM sync slots", or "supporter presets" on the GitHub Sponsors page will get Hub PRs closed under the `2026-10-14` rule. *Mitigation:* Audit tier text before rollout — state explicitly on the Sponsors page that 100% of RuneLite plugin features are free for all players.
* **Risk 3 — `GIM Utilities` 200k-Token Auto-Review Ceiling (`R05`):** `group-ironman-plugin` sits near `198k` tokens (`#20149`). *Mitigation:* Keep `SupportBar` compact (`~60–80` lines, `<600` tokens) and run `python3 tools/tokens.py --check` (`<190k` target, `<200k` hard limit) before opening the GIM PR.
* **Risk 4 — `Combat & Skilling Vitals` `README.md` Length (`preflight.sh:253`):** `combat-vitals-plugin/README.md` is currently 463 lines (triggering `preflight.sh`'s `>120` line warning) and has `PanelLayoutTest` checking walkthrough headings (`LESSONS.md #11`). *Mitigation:* Add the 2-line `## Support` footer without altering tab walkthrough headings, and run `./gradlew test` (`PanelLayoutTest` + `DocsLinksTest`).
* **Risk 5 — `Quest Route` Has No `*Config` Class Yet (`QuestpathPlugin.java:117`):** Adding `hideSupportLinks` to `questpath-plugin` either requires creating `QuestpathConfig` (`@ConfigGroup("quest-route")`, freezing the slug!) or passing `() -> false` for `hideSupportLinks` until `QuestpathConfig` lands. *Mitigation:* Verify slug availability on `api.runelite.net` (`LESSONS.md #12` — `questpath` is taken, `quest-route` is our slug) before freezing `@ConfigGroup`.

### 6.2 Adversarial Test Plan (Required Before Any Rollout PR Merges)

1. **Blank / Disabled URL Gate:** With `SPONSOR_URL = ""` or `hideSupportLinks() == true`, `SwingDriver` headless test asserts the `Support` button is not visible (`!isVisible()` / absent from container) and cannot be triggered.
2. **Zero Unsolicited Browser Launch:** Instantiating the plugin, running `startUp()`, logging in (`GameState.LOGGED_IN`), bumping `/version.txt`, resetting config, and importing settings JSON (`Share settings`) invoke `LinkBrowser.browse` **zero times**; `LinkBrowser.browse` fires **only** on an explicit Swing `doClick()` on `Guide` or `Support`.
3. **Fresh-Install Non-Intrusiveness:** When `seenVersion` is `null`/`""` and `startedLoggedIn == true`, opening the sidebar renders the main plugin tool immediately (with `SupportBar` quietly at the bottom), never blocking the panel with a modal or full-panel wall.
4. **225 px Width & No Horizontal Scrollbar:** Render `SupportBar` inside a `225 px`-wide `PluginPanel` in headless `SwingDriver` and assert `preferredSize.width <= 225` with non-overlapping `Guide` · `Report bug` · `Support` buttons (`LESSONS.md #16`).
5. **Static Compliance Gates:** `scripts/preflight.sh --build`, `HubRulesTest`, and `python3 tools/tokens.py --check` pass (`0` `java.awt.Desktop`, `0` `LinkBrowser.open`, `0` `OkHttpClient`, `<200k` tokens, valid YAML in `.github/FUNDING.yml`).

---

## 7. Step-by-Step Rollout Checklist

- [ ] **Step 1 — Board Pre-Flight on GitHub (`VinnyVanGogh` account):**
  - Complete GitHub Sponsors onboarding + Stripe payout setup at `https://github.com/sponsors/accounts`.
  - Write Sponsors bio & tier descriptions stating explicitly: *"Supports open-source RuneLite plugin development. Every plugin and feature is 100% free for all players — sponsorship never gates features."* (Zero RWT/GP mentions, zero plugin perks.)
  - Publish the page and confirm `curl -sI https://github.com/sponsors/VinnyVanGogh` returns **`HTTP/2 200`**.
  - Optional 1-minute multiplier: create `VinnyVanGogh/.github` containing `FUNDING.yml` (`github: VinnyVanGogh`) and tick *Settings → General → Features → Sponsorships* on each plugin repo.
- [ ] **Step 2 — Merge & Align Template Modules in `runelite-plugin-dev` (`RUNELITE-500` + `RUNELITE-366`):**
  - Finish & merge `RUNELITE-500` (`task-91a0a490`, `report-bug` module with `https://discord.gg/5kGk7aRDN8` and `supportSection = "support"`).
  - Execute `RUNELITE-366` (`task-e23f36ae`) incorporating the **6 adjustments in Section 5**: `SupportBar` (`Guide` · `Report bug` · `Support`), `SPONSOR_URL = "https://github.com/sponsors/VinnyVanGogh"`, `hideSupportLinks` in `supportSection`, fresh-install guard on `ReleaseNotesCard`, `template/core/.github/FUNDING.yml`, `template/core/README.md` `## Support` footer, and `forbidden-features.md` `2026-10-14` update.
- [ ] **Step 3 — Roll Out Across All 7 Owned Plugin Repos (One PR per Repo, Never Bundled):**
  1. **`combat-vitals-plugin`** (*Live on Hub* — adds `.github/FUNDING.yml`, `README.md` `## Support`, `SupportBar` + `report-bug`; verify `PanelLayoutTest` & `DocsLinksTest`, then 1-line `commit=` PR to `runelite/plugin-hub`).
  2. **`group-ironman-plugin`** (*Open Hub PR `#20149`* — **check `tools/tokens.py --check` `<198k` first**, or land right after `task-1cab111b` token split so `#20149` stays `reviewbot`-eligible).
  3. **`player-compare-plugin`** (*Pre-Hub* — `.github/FUNDING.yml`, `README.md` `## Support`, `SupportBar` in `PlayerComparePanel`, `hideSupportLinks` in `PlayerCompareConfig`).
  4. **`bank-views-plugin`** (*Pre-Hub* — `.github/FUNDING.yml`, `README.md` `## Support`, `SupportBar` in sidebar, `hideSupportLinks` in `BankViewsConfig`; keep chat `UpdateNotes` sponsor-free).
  5. **`return-sets-plugin`** (*Pre-Hub* — `.github/FUNDING.yml`, `README.md` `## Support`, `SupportBar` in `ReturnSetsPanel`, `hideSupportLinks` in `ReturnSetsConfig`).
  6. **`build-guard-plugin`** (*Pre-Hub* — `.github/FUNDING.yml`, `README.md` `## Support`, `SupportBar` in `BuildGuardPartyPanel`, `hideSupportLinks` in `BuildGuardConfig`; keep chat `UpdateNotes` sponsor-free).
  7. **`questpath-plugin`** (*Pre-Hub* — `.github/FUNDING.yml`, `README.md` `## Support`, `SupportBar` in `QuestpathPanel`; confirm `"quest-route"` config group before adding `QuestpathConfig`).

---

## 8. Numbered Sources (Checked `2026-11-20`)

1. **GitHub Docs — *Displaying a sponsor button in your repository* (`FUNDING.yml` specification & usage limits, checked 2026-11-20):** <https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/displaying-a-sponsor-button-in-your-repository>
2. **RuneLite Wiki — *Rejected or Rolled-Back Features* (including `10/14/2026` prohibition on paid external services and `LinkBrowser.browse` vs `Desktop.browse` rule, checked 2026-11-20):** <https://github.com/runelite/runelite/wiki/Rejected-or-Rolled-Back-Features>
3. **Adam (`Adam1210`, RuneLite lead creator) — Public statement endorsing voluntary Plugin Hub creator donation links on `r/2007scape` (`comments/1brpcsb`, checked 2026-11-20):** <https://www.reddit.com/r/2007scape/comments/1brpcsb/i_checked_runelites_patreon_for_the_first_time/>
4. **RuneLite Base Client — `InfoPanel.java` (`"Become a patron"` button calling `LinkBrowser.browse`, checked 2026-11-20):** <https://github.com/runelite/runelite/blob/master/runelite-client/src/main/java/net/runelite/client/plugins/info/InfoPanel.java> & <https://github.com/runelite/runelite/wiki/Info-Panel>
5. **RuneLite Base Client — `runelite.properties` (`runelite.patreon.link=https://www.patreon.com/runelite`) & `LinkBrowser.java` (checked 2026-11-20):** <https://github.com/runelite/runelite/blob/master/runelite-client/src/main/resources/net/runelite/client/runelite.properties> & <https://github.com/runelite/runelite/blob/master/runelite-client/src/main/java/net/runelite/client/util/LinkBrowser.java>
6. **Precedent #1 — *Inventory Setups* v1.26.0 (`dillydill123/inventory-setups` @ `16f2c0a3`, `InventorySetupsUpdateNewsPanel.java:27-136`, `InventorySetupsPluginPanel.java:253-277, 649`, `README.md` `## Donations`, checked 2026-11-20):** <https://github.com/dillydill123/inventory-setups/tree/16f2c0a319672c2e19738276a17de63aea7216fa>
7. **Precedent #2 — *Quest Helper* (`Zoinkwiz/quest-helper` @ `02315c94`, `.github/FUNDING.yml`, `README.md` `## Donating`, `QuestHelperPanel.java`, checked 2026-11-20):** <https://github.com/Zoinkwiz/quest-helper/tree/02315c942aa4aa27f66ab7e01c4406c6f7093113>
8. **Precedent #3 — *Sailing* by RuneLite Maintainer `LlemonDuck` (`LlemonDuck/sailing` @ `850814f1`, `README.md` `buymeacoffee.com/llemonduck` link, checked 2026-11-20):** <https://github.com/LlemonDuck/sailing/tree/850814f1a33b403d18169faf511ec46ab3c5fa5a>
9. **Merged Hub PR — *Update InventorySetups to v1.26.0* (`runelite/plugin-hub#16922`, `build=standard` migration with `Donate` button, checked 2026-11-20):** <https://github.com/runelite/plugin-hub/pull/16922>
10. **Precedent #4 — *Emote Clue Items* (`larsvansoest/emote-clue-items` @ `2ab1220c`, `README.md` PayPal donation link, checked 2026-11-20):** <https://github.com/larsvansoest/emote-clue-items/tree/2ab1220cbccba512c2f6744b217c266524e70be9>
11. **Precedent #5 — *Watchdog* (`adamk33n3r/runelite-watchdog`, `ko-fi.com/adamk33n3r` support link, checked 2026-11-20):** <https://github.com/adamk33n3r/runelite-watchdog>
12. **Precedent #6 — *Dude, Where's My Stuff?* (`Thource/dude-wheres-my-stuff`, `ko-fi.com/thource` support link, checked 2026-11-20):** <https://github.com/Thource/dude-wheres-my-stuff>
13. **Closed Hub PR — *Varrock: GE Flipping Companion* (`runelite/plugin-hub#19414`, closed over supporter-only companion features, Oct 2026):** <https://github.com/runelite/plugin-hub/pull/19414> & <https://github.com/MrKelsier/varrock-runelite-plugin>
14. **Blocked Hub PR — *Varrock: GE Flipping Companion resubmission* (`runelite/plugin-hub#19415`, maintainer quote *"we dont accept new plugins with paid services"*, Oct–Nov 2026):** <https://github.com/runelite/plugin-hub/pull/19415>
15. **Hub PR Reviewer Warning — *AutoFlip* (`runelite/plugin-hub#19621`, maintainer quote *"if you have any features locked behind a paywall the plugin will not be accepted"*, Oct–Nov 2026):** <https://github.com/runelite/plugin-hub/pull/19621>
16. **Closed Hub PR — *RunePerks* (`runelite/plugin-hub#16068`, optional sponsor/ad banner plugin closed without merge, 2026):** <https://github.com/runelite/plugin-hub/pull/16068>
17. **Local Authoritative Hub Rules Reference (`RUNELITE-217`, `2026-11-16`):** [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md) (`R01`–`R26`)
18. **Local Plugin Hub Preflight & Packaging Rules:** [`scripts/preflight.sh`](../../scripts/preflight.sh), [`LESSONS.md`](../../LESSONS.md), and [`template/core/src/test/java/__PKGPATH__/HubRulesTest.java`](../../template/core/src/test/java/__PKGPATH__/HubRulesTest.java)
19. **RuneLite Website Plugin Hub Page Renderer (`runelite/runelite.net`, checked 2026-11-20):** <https://github.com/runelite/runelite.net> & <https://runelite.net/plugin-hub/>
20. **RuneLite Plugin Hub Repository & Manifest Documentation (`runelite/plugin-hub` `README.md` & `ExternalPluginManifest.getSupport()`, checked 2026-11-20):** <https://github.com/runelite/plugin-hub/blob/master/README.md> & <https://static.runelite.net/api/runelite-client/net/runelite/client/externalplugins/ExternalPluginManifest.html>
21. **RuneLite Wiki — *Information about the Plugin Hub* & *Plugin Hub Review* (checked 2026-11-20):** <https://github.com/runelite/runelite/wiki/Information-about-the-Plugin-Hub> & <https://github.com/runelite/runelite/wiki/Plugin-Hub-Review>
22. **Owned Plugin Entry Points (`~/Documents/dev/runelite_plugins/10-plugins-owned/`, inspected 2026-11-20):** `CombatVitalsPlugin.java`, `GroupIronmanPlugin.java`, `QuestpathPlugin.java`, `PlayerComparePlugin.java`, `BankViewsPlugin.java`, `ReturnSetsPlugin.java`, `BuildGuardPlugin.java`
23. **RuneLite `ConfigPanel.java` (`@ConfigItem` supported Swing types, checked 2026-11-20):** <https://github.com/runelite/runelite/blob/master/runelite-client/src/main/java/net/runelite/client/plugins/config/ConfigPanel.java>
24. **StayPoint `RUNELITE-500` (`task-91a0a490`, commit `379cdfd`, `2026-11-20`):** `template/modules/report-bug/inject/config.java` (`supportSection = "support"`) & `MODULE.md` (`https://discord.gg/5kGk7aRDN8`)
25. **Jagex Legal Portal — *Fan Content Policy* (non-commercial access & creator sponsorship rules, checked 2026-11-20):** <https://legal.jagex.com/docs/policies/fan-content-policy>
26. **StayPoint `RUNELITE-360` (`task-69784206`, commit `4c6328e`, `2026-11-18`):** `docs/research/plugin-idea-scan-2026-11.md` & live Hub index `https://api.runelite.net/runelite-1.13.7/pluginhub`
27. **Community Context on October 2026 Paid-Plugin Backlash (`r/2007scape`, checked 2026-11-20):** <https://www.reddit.com/r/2007scape/comments/1s3k2yy/i_made_a_runelite_plugin_that_autorecords_your/>, <https://www.reddit.com/r/2007scape/comments/1sbg7qa/whats_with_this_new_trend_of_p2w_premium_rl/>, & <https://www.reddit.com/r/2007scape/comments/1scqlvj/i_removed_a_paywall_on_a_hub_plugin/>
28. **RuneLite Official Agent Guidelines (`runelite/example-plugin/blob/master/AGENTS.md`, checked 2026-11-20):** <https://github.com/runelite/example-plugin/blob/master/AGENTS.md>
29. **Jagex — *Third-Party Client Guidelines* (published `2022-06-01`, enforced `2022-06-17`, checked 2026-11-20):** <https://secure.runescape.com/m=news/third-party-client-guidelines?oldschool=1>
30. **Jagex Legal — *Macro and Client Features Not Permitted* (checked 2026-11-20):** <https://legal.jagex.com/docs/rules/macro-and-client-features-not-permitted>
31. **GitHub Site Policy — *GitHub Sponsors Additional Terms* (Section 1.1 Acceptable Use & Section 2 Payment/Fees, checked 2026-11-20):** <https://docs.github.com/en/site-policy/github-terms/github-sponsors-additional-terms>
32. **GitHub Site Policy — *GitHub Acceptable Use Policies* (checked 2026-11-20):** <https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies>
