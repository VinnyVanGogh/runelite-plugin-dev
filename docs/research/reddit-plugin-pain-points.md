# Reddit & RuneLite GitHub Pain Points, GIM Frustrations & Plugin Requests

**Date:** 2026-12-11  
**Task:** `RUNELITE-843` (`task-b55d5128`)  
**Scope:** Docs-only research scan across public `r/ironscape`, `r/2007scape`, `runelite/runelite` GitHub issues/discussions, and `christoabrown/group-ironmen-tracker` GitHub issues, mapped against our 11 owned plugins and RuneLite Plugin Hub rules (`R01`–`R26` in [`docs/runelite/hub-rules.md`](../runelite/hub-rules.md)).

---

## 0. Method, Verification & Privacy Limits

- **Sources queried (live web index, 2026-12-11):** Public search results and verbatim snippets from `r/ironscape`, `r/2007scape`, `github.com/runelite/runelite`, and `github.com/christoabrown/group-ironmen-tracker`.
- **Citation discipline:** Every thread, issue, URL, and short player quote below comes verbatim from retrieved search results. Where the search index omitted an exact post creation date, the date is explicitly marked **`unverified (date omitted in search snippet)`** rather than inferred. No threads or quotes were fabricated.
- **Privacy:** Zero personal RuneScape Names (RSNs) and zero Reddit/GitHub personal handles are reproduced.
- **Owned plugin capabilities verified against `origin/main` READMEs & docs on 2026-12-11:**
  - **GIM Utilities** (`group-ironman-plugin`), **Combat & Skilling Vitals** (`combat-vitals-plugin`), **Quest Route** (`questpath-plugin`, verified via [`docs/overlay-audit.md`](../overlay-audit.md) and [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md)), **BH Mate** (`bh-mate-plugin`), **Bank Views** (`bank-views-plugin`), **Return Sets** (`return-sets-plugin`), **Build Guard** (`build-guard-plugin`), **Player Compare** (`player-compare-plugin`), **Skill Boosts** (`skill-boosts-plugin`), **Shopping Run** (`group-shopping-plugin`), and **Discord Runner** (`discord-relay-plugin`).

---

## 1. Executive Summary: Portfolio Coverage at a Glance

Across **24 concrete, cited player pain points** (plus 6 commonly requested **forbidden** features that must not be built):

| Coverage bucket | Count | Items |
| --- | --- | --- |
| **Already solved by our plugins** | 16 | `#1`–`#9`, `#15`, `#18`–`#23` |
| **Solved with a small feature gap (or active in-flight task)** | 7 | `#10` (NMZ/melee 20-min timer), `#11` (bow string spool/extra containers), `#12` (GOTR/ZMI RC suite `RUNELITE-467`), `#13` (stew re-boost timer edge case), `#14` (Varlamore thieving `RUNELITE-464`), `#16` ("Quest unlocked!" level-up toast), `#17` ("Quest Junk / Safe to Drop" bank view) |
| **Net-new plugin ideas (Hub-compliant)** | 1 bundle (2 viable ideas) | `#24` (Minimal hotkey stopwatch; Ironman general-store & rich item tooltips) |
| **Explicitly cut / Hub-forbidden traps** | 6 | Wilderness combat-bracket alarm (`R23`), boss hazard predictors (`R22`), 1-click bank sort / regear (`R13`/`R24`), click-blocking attack styles (`R23`/`R24`), moving core sidebar tabs (`R24`), universal Ironman ground-item ownership filter (client API limit) |

### Key Community Sentiment Signals (2026)

Three recurring community complaints on `r/2007scape` and `r/ironscape` directly shape how we build and talk about our plugins:

1. **Client performance & "vibe-coded bloatware" fatigue:** Players complain that *"many people in #support ... just install random vibe coded bloatware and crashes on them"* ([`1wfevb6`](https://www.reddit.com/r/2007scape/comments/1wfevb6/must_have_plugins_runelite/)) and *"A LOT of runelite plugins being added lately have glaring performance issues because the plugin 'functions' but not in a well thought out or optimised way"* ([`1w5o19g`](https://www.reddit.com/r/2007scape/comments/1w5o19g/introducing_bank_tag_folders/)). Our `< 1 ms/tick` `PerfProbe` budgets are a real differentiator.
2. **Paywall & external-server distrust:** Following the October 2026 `R25` paid-services ban ([`docs/research/donation-links-2026-11.md`](donation-links-2026-11.md)) and client-freeze / missing-Hub reports on external-API GIM trackers ([`1s2q6bx`](https://www.reddit.com/r/2007scape/comments/1s2q6bx/runelite_flient_freezes_randomly_any_suggestions/), [`group-ironmen-tracker#84`](https://github.com/christoabrown/group-ironmen-tracker/issues/84)), players strongly favor **100% free, no-external-server** plugins.
3. **Instant allergy to AI-sounding ad copy:** On a popular plugin showcase post ([`1mlarbu`](https://www.reddit.com/r/2007scape/comments/1mlarbu/psa_if_you_like_to_afk_skill_you_need_to_try_the/)), commenters immediately mocked AI-style phrasing (*"Yup. It has the AI tramp stamp: —"*). Showcase posts must read like a normal OSRS player explaining a concrete fix.

---

## 2. Concrete Pain Points & Plugin Requests (24 Cited Items)

### A. Group Ironman (GIM) Frustrations & Tracker Complaints

#### 1. Missing Group Storage audit log ("who took our mega-rare?") & unorganized shared storage
- **Sources:**
  - *Lost Shadow in GIM Storage* — `r/2007scape` (`unverified`, date omitted in search snippet; 684 upvotes / 247 comments) — <https://www.reddit.com/r/2007scape/comments/1sb02kc/lost_shadow_in_gim_storage/>
  - *Group Ironman Shared Storage could be improved upon.* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/15r57fu/group_ironman_shared_storage_could_be_improved/>
- **Player quotes:**
  > *"If the Shadow isnt back in GIM, you know someone stole it and they wont tell you who. The only response theyve given to posts like these are 'we checked and someone took it out'."* (`1sb02kc`)
  > *"the GIM shared storage is just impossible to organize and so irritating to use sometimes... I'm not asking for anything crazy like an audit log or shared storage tabs"* (`15r57fu`)
- **Our plugin coverage:** **Solved** by **GIM Utilities** (`Storage` tab collapsible **Changes** audit log of the last 200 committed saves + `Log` tab + Discord storage alerts via **Discord Runner**) and **Bank Views** (applies read-only grouped views directly to Group Storage).
- **Hub compliance:** **Allowed with precedent.** Reads local container saves and syncs only within the opted-in GIM roster via RuneLite `PartyService` (`R15` N/A for GIM core; `R23` no third-party crowdsourcing; `R24` manual party join). *Note:* Bank Views' grouped widget layout on `SharedBank` shares the existing `R24` `setAction` review tracked in [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md) task #12.

#### 2. Finding which teammate holds an item without alt-tabbing to a browser ("who has the dragon pickaxe?")
- **Sources:**
  - *Name a Runelite plugin you think more people should know about* — `r/2007scape` (`unverified`, date omitted in search snippet; 972 upvotes / 546 comments) — <https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/>
  - *GIM bank sharing plugin?* — `r/ironscape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/ironscape/comments/1i5x2p5/gim_bank_sharing_plugin/>
- **Player quote:**
  > *"You just go to the website groupiron.men and you see all of it in one place. Want to know which fucker has the dragon pickaxe?"* (`171ixwt`)
- **Our plugin coverage:** **Solved** by **GIM Utilities** (`Find` tab + in-chat `::find <item>` command with item shorthands and presets, searching every member's bank, inventory, worn gear, rune pouch, quiver, seed vault, log basket/fish barrel/coal bag, and group storage — entirely inside RuneLite).
- **Hub compliance:** **Allowed with precedent.** Local console chat output (`ChatMessageManager.queue`, `R24`), RuneLite `PartyService` only (no external server, no `R15` IP warning), opted-in GIM roster only (`R23`).

#### 3. External GIM website setup pain, trust hesitation, and third-party server/Hub outages (`groupiron.men`)
- **Sources:**
  - *Anyone heard of RuneLite Plugin "Group Ironman Tracker" / groupiron.men* — `r/ironscape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/ironscape/comments/1b8do18/anyone_heard_of_runelite_plugin_group_ironman/>
  - *Plugin Missing and no Longer Working* — `christoabrown/group-ironmen-tracker` GitHub Issue `#84` (`2026-05-12`, date stated in issue body) — <https://github.com/christoabrown/group-ironmen-tracker/issues/84>
- **Player quotes:**
  > *"A GIM member is recommending it, but can't find anything online about it... Let me know if you've used it / think it's safe!"* / *"I tried setting up idk if I didn't anything wrong , is not showing the 2 members that downloaded already ... Need to setup a group on the groupiron.men site."* (`1b8do18`)
  > *"I installed the plugin on my client yesterday (5/12/2026) and set up a group on the website... Now today, I get on to find the plugin missing from my client and no longer shows up on the Runelite plugin hub"* (`#84`)
- **Our plugin coverage:** **Solved** by **GIM Utilities** (zero external website or account, 1-click **Create group key** → **Copy / Paste**, runs strictly over RuneLite's built-in `PartyService`; teammates without the plugin still appear on the Group tab using the in-game Group channel + public OSRS hiscores).
- **Hub compliance:** **Allowed with precedent.** Zero third-party HTTP (`R15` N/A), manual per-session **Join group sync** click (`R24` / PR `#19833` — never auto-joins Party on login), `Filepath` API (`R02`), `< 200k` tokens (`R05`).

#### 4. GIM Tracker plugin causing random RuneLite client freezes
- **Source:**
  - *Runelite flient freezes randomly - any suggestions?* — `r/2007scape` (`unverified`, date omitted in search snippet; 36 comments) — <https://www.reddit.com/r/2007scape/comments/1s2q6bx/runelite_flient_freezes_randomly_any_suggestions/>
- **Player quote:**
  > *"Do you happen to have the Group Ironmen Tracker Plugin? I checked the logs (%userprofile%\.runelite\logs\) as suggested by other users and saw that it was constantly erroring on the GIM tracker ... I disabled and removed the GIM Tracker Plugin and has been running smoothly ever since."*
- **Our plugin coverage:** **Solved** by **GIM Utilities** (no external HTTP polling loop; strict `PerfProbe` / `*PerfTest` budgets of `< 1 ms` avg / `< 5 ms` max per client tick and `< 100 ms` EDT stall guard).
- **Hub compliance:** **Allowed with precedent.** Async-only I/O (`R16`), no `Thread.sleep` (`R12`), event-driven updates (`R21`), no `java.lang.management` in `src/main`.

#### 5. Missing in-client group drop log & catching up after offline teammates play
- **Sources:**
  - *Feature request: Drop log* — `christoabrown/group-ironmen-tracker` GitHub Issue `#87` (`unverified`, date omitted in search snippet) — <https://github.com/christoabrown/group-ironmen-tracker/issues/87>
  - *I HIGHLY recommend GIM groups get these plugins for their discords. It helps feel connected even when not playing together.* — `r/ironscape` (`unverified`, date omitted in search snippet; 95 upvotes) — <https://www.reddit.com/r/ironscape/comments/1fkmhac/i_highly_recommend_gim_groups_get_these_plugins/>
- **Player quotes:**
  > *"Is is possible to add a drop log system to the website? It would be fun to log on and see what drops or collection logs my group members..."* (`#87`)
  > *"It helps feel connected even when not playing together."* (`1fkmhac`)
- **Our plugin coverage:** **Solved** by **GIM Utilities** (`Log` tab with *Since you last played* on top, 2,000 events / 30 days across restarts, automatic quiet backfill on sync join, and offline member snapshot retention) + **Discord Runner** (live embeds + daily digest).
- **Hub compliance:** **Allowed with precedent.** Local storage via `Filepath` API (`R02`); Discord calls isolated in opt-in **Discord Runner** (`R15` warning + `User-Agent`).

#### 6. Shared GIM grind/shopping plans & Group Storage valuation
- **Sources:**
  - *Updated GIM Google Docs?* — `r/ironscape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/ironscape/comments/1r9rgmx/updated_gim_google_docs/>
  - *Add support for group ironman storage to bank plugin's value feature* — `runelite/runelite` GitHub Issue `#14251` (`unverified`, date omitted in search snippet) — <https://github.com/runelite/runelite/issues/14251>
- **Player quote:**
  > *"Been using https://groupiron.men/ since it came out, great site, nothing for writing your plans though."* (`1r9rgmx`)
- **Our plugin coverage:** **Solved** by **Shopping Run** (shared solo/party shopping lists, item requests with *"I'll get it"* claims, quest presets, live group held counts, and *Path to* routing) + **GIM Utilities** (`Storage` & `Banks` total GE value) + **Bank Views** (Value/Alch tiers on Group Storage).
- **Hub compliance:** **Allowed with precedent.** Cross-plugin sync via `PluginMessage` (`R06`, zero reflection), RuneLite `PartyService` only (`R15` N/A), `long` price math (`R19`).

#### 7. Multi-channel Discord webhooks for GIM drops/clogs & webhook leaks when sharing RuneLite profiles
- **Sources:**
  - *Any plugins that work for sending collection log/loot drops from our group ironman chat to discord?* — `r/ironscape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/ironscape/comments/1mg1qa1/any_plugins_that_work_for_sending_collection/>
  - *Runescape-discord plug in/bot* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/17cgwp1/runescapediscord_plug_inbot/>
  - *Dink Plugin Issue.* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1t3rm6t/dink_plugin_issue/>
- **Player quotes:**
  > *"We got one that works at logging all of our group ironman messages to discord but would really like the loot/log slot one working!"* (`1mg1qa1`)
  > *"Do you also know if you can insert more than one weebhook (to different textchannels) in the same plug-in?"* (`17cgwp1`)
  > *"so i gave him [my runelite profile] and whenever he achieves something in the game ... it shows up in the discord wich he isnt apart of"* (`1t3rm6t`)
- **Our plugin coverage:** **Solved** by **Discord Runner** + **GIM Utilities** (up to 100 named multi-channel webhook connections, leader-shared webhooks for your GIM roster, message-editing bursts/digests to cut channel spam, and **Export** using one-way SHA-256 URL hashes so raw webhooks never leak in shared configs).
- **Hub compliance:** **Allowed with precedent.** Opt-in `Post to Discord` default `false`, `R15` IP warning + custom `User-Agent`, official Discord webhook domains only, local screenshots via `DrawManager` (`R13`), `PluginMessage` contract (`R06`).

---

### B. Skilling, AFK, Idle Alerts & Boosts Pain Points

#### 8. Core Idle Notifier lags on long animations or false-triggers on animation resets (Campfires, WC, MLM)
- **Sources:**
  - *Forester's Campfire Update* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1kyuave/foresters_campfire_update/>
  - *Runelite idle notifications not working.* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/101wbhk/runelite_idle_notifications_not_working/>
  - *Mining idle alert not working in runelite* — `r/2007scape` (comment states `January 2026`; post date `unverified`) — <https://www.reddit.com/r/2007scape/comments/jqypj2/mining_idle_alert_not_working_in_runelite/>
- **Player quotes:**
  > *"My runelite idle notifier plugin takes ages to notify me because the long animations means that technically my character isn't idle."* (`1kyuave`)
  > *"when idle animation is checked, you get a notification when the animation resets. For example when mining and the vein is still active but the animation starts over, which is annoying."* (`101wbhk`)
- **Our plugin coverage:** **Solved** by **Combat & Skilling Vitals** (activity-aware stopped-gathering, spot-moved, and Make-X alerts with remaining-input ETAs that stay quiet when walking off, banking, or dropping; full MLM/rock timers in `RUNELITE-461`).
- **Hub compliance:** **Allowed with precedent.** Matches core `Idle Notifier`, `Mining`, `Motherlode Mine`, and `Woodcutting` (`R21` event-driven tracking).

#### 9. Rigid OS-level notifications — wanting custom audio alerts that work with game sound muted
- **Sources:**
  - *Thinking About a Native Idle Notifier: More questions from Gengis* — `r/2007scape` (`unverified`, date omitted in search snippet; 187 upvotes) — <https://www.reddit.com/r/2007scape/comments/1k72bgz/thinking_about_a_native_idle_notifier_more/>
  - *Name a Runelite plugin you think more people should know about* — `r/2007scape` (972 upvotes) — <https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/>
  - *IdleNotifications Custom Sound Selection* — `runelite/runelite` GitHub Discussion `#18038` (`unverified`, date omitted in search snippet) — <https://github.com/runelite/runelite/discussions/18038>
- **Player quotes:**
  > *"It would also be nice for the notification sound to be separate from game audio so you can still hear it with the game muted."* (`1k72bgz`)
  > *"Notifications are one of the best parts about Runelite but having so little control over them and being at the OS level sucksss."* (`171ixwt`)
- **Our plugin coverage:** **Solved** by **Combat & Skilling Vitals** (3 synthesized sound packs, offline Kokoro voice lines, user custom WAVs, repeating alarms that stop on click/key/XP, sidebar mute, and volume decoupled from game audio).
- **Hub compliance:** **Allowed with precedent.** Uses `@Inject AudioPlayer` (`R01`, zero `javax.sound`), `Filepath` API (`R02`), `getResourceAsStream` (`R04`), and Apache-2.0 Kokoro voice files (`R17`).

#### 10. AFK combat 20-minute auto-retaliate cutoff & Gemstone Crab AFK logout traps
- **Sources:**
  - *Is there runelite plugin thats specificly notifies you when your auto-retaliate starts idling? (nmz)* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1ap7l49/is_there_runelite_plugin_thats_specificly/>
  - *Is there a plugin to notify you every 10 minutes? (for afking crab).* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1mjwthj/is_there_a_plugin_to_notify_you_every_10_minutes/>
  - *Idle Notifier does not notify when auto-retaliate stops after 20 minutes afk* — `runelite/runelite` GitHub Issue `#17863` (`unverified`, date omitted in search snippet) — <https://github.com/runelite/runelite/issues/17863>
- **Player quote:**
  > *"I can't seem to get idle notifier to work specifically in situations like NMZ or splashing where i'm still being attacked but not retaliating back."* (`1ap7l49`)
- **Our plugin coverage:** **Solved + Small feature gap** in **Combat & Skilling Vitals** — Splashing mode (20-minute no-input warning + logout/casting clock), Gemstone Crab mode (HP %, burrow countdown, shell timer, cave arrow/outline, chime alerts), and NPC Aggression 10-minute timer are built. **Small feature gap:** expose the 20-minute auto-retaliate warning generically for melee/NMZ AFK combat outside splashing.
- **Hub compliance:** **Allowed with precedent.** Local client timer only; no input automation (`R13`), no high-end PvM boss mechanics (`R22`; `gemstone-crab-timer` & `gemstone-crab-alert` are live Hub precedents).

#### 11. Single umbrella plugin for skilling containers & full-inventory tracking
- **Sources:**
  - *Inventory Plugin* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1mnf2or/inventory_plugin/>
  - *Plug-in for full inventory?* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1auvbbo/plugin_for_full_inventory/>
- **Player quote:**
  > *"Is there a plugin that shows the space used/available for items like the log basket and bow string spool in runelite? ... I don't think there's an umbrella plugin that covers them all"* (`1mnf2or`)
- **Our plugin coverage:** **Solved + Small feature gap** in **Combat & Skilling Vitals** — already unifies log/forestry basket, fish/fish sack barrel, coal bag, essence pouches, two-colour open-container side pillar, and full-inventory alerts. **Small feature gap:** add bow string spool (plus plank sack / herb sack if token budget allows under `R05`).
- **Hub compliance:** **Allowed with precedent.** Local varbit/chat/inventory tracking; Hub precedents `fish-barrel`, `log-basket`, `coal-bag-plugin`, `essence-pouch-tracking`.

#### 12. Unified Runecrafting tracker (GOTR, ZMI, traditional altars) & Magic alch session counter
- **Sources:**
  - *What Runelite plugin do you wish existed?* — `r/2007scape` (`unverified`, date omitted in search snippet; 63 upvotes / 281 comments) — <https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/>
  - *Can someone make a Runelite plugin that shows how many alchs I've done?* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/vluvkp/can_someone_make_a_runelite_plugin_that_shows_how/>
- **Player quotes:**
  > *"Something that accurately tracks runes crafted over GOTR, ZMI, and traditional crafting."* (`1s5ku1g`)
  > *"Similar to the fishing or cooking plugins where its tells you how many you have fished and cooked and how many you're doing per hour, there doesn't [exist one for alchs]"* (`vluvkp`)
- **Our plugin coverage:** **Solved (alchs/Magic badge) + In-progress gap (RC suite)** in **Combat & Skilling Vitals** — Magic skilling badge already tracks skilling-spell session counts, actions/h, and remaining inputs/ETA; full GOTR/ZMI/traditional Runecrafting suite is queued in `RUNELITE-467` / `RUNELITE-559`.
- **Hub compliance:** **Allowed with precedent** for rune/lap/alch counting (`R21`). **Restricted (`R22`/`R24`):** never include GOTR "autopilot" input or ZMI automatic optimal-tile solvers.

#### 13. Hating spicy stew RNG & hunting the wiki for the best non-random skill boost
- **Sources:**
  - *Stews freaking suck.* — `r/2007scape` (`unverified`, date omitted in search snippet; 441 upvotes / 216 comments) — <https://www.reddit.com/r/2007scape/comments/17dy577/stews_freaking_suck/>
  - *How the fuck do you spicy stew boost?* — `r/ironscape` (`unverified`, date omitted in search snippet; 95 upvotes / 151 comments) — <https://www.reddit.com/r/ironscape/comments/1w3qnow/how_the_fuck_do_you_spicy_stew_boost/>
- **Player quotes:**
  > *"Or go for the middle ground, go on the wiki and lookup 'temporary boosts' and find the highest one that's not random."* (`17dy577`)
  > *"What happens is the Runelite timer and the actual stat boost timer desynchronise because it resets on Runelite when you drink another sip but the timer in game continues from the first boost."* (`1w3qnow`)
- **Our plugin coverage:** **Solved + Small feature gap** — **Skill Boosts** lists every temporary boost across all 24 skills, tags what you **Have / Can make / Can obtain**, ranks **deterministic boosts ahead of random stews**, and answers `best-for` over `PluginMessage`. **Combat & Skilling Vitals** carries the Preserve-aware boost drain timer. **Small feature gap:** verify CV's boost drain timer does not reset on secondary sips when a stat-drain cycle is already active (`1w3qnow`).
- **Hub compliance:** **Allowed with precedent.** Bundled static `boosts.json` via `getResourceAsStream` (`R04`), zero network calls (`R15` N/A), `PluginMessage` only (`R06`).

#### 14. Direct Varlamore Wealthy Citizen & House Thieving alerts (without Chat Notifications hacks)
- **Sources:**
  - *Anyway to setup an alert when a Wealthy Citizen is distracted in Runelite?* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1bm07zo/anyway_to_setup_an_alert_when_a_wealthy_citizen/>
  - *Tip for people doing the new thieving activities AFK on Runelite* — `r/2007scape` (`unverified`, date omitted in search snippet; 29 upvotes) — <https://www.reddit.com/r/2007scape/comments/1bju2i5/tip_for_people_doing_the_new_thieving_activities/>
- **Player quote:**
  > *"I'm aware there is a notification in chat, it would just be great if there was a more direct alert."* (`1bm07zo`)
- **Our plugin coverage:** **In-progress gap** in **Combat & Skilling Vitals** — tracked in `RUNELITE-464` (Thieving parity replacing `varlamore-house-thieving`, `rogues-den`, and `Pyramid Plunder`).
- **Hub compliance:** **Allowed with precedent.** Hub plugin `varlamore-house-thieving` is accepted (MIT licensed — credit in `THIRD_PARTY_NOTICES.md` if any code is reused per `R17`). Never modify Blackjacking menus (`R24`).

---

### C. Quest Routing, Ironman Prep & Bank Quest-Junk Pain Points

#### 15. Multi-quest batch item lists, pre-made quest bank tabs, and Ironman optimal order with early diaries
- **Sources:**
  - *Quest Item Checklist?* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/u26a5z/quest_item_checklist/>
  - *Optimal quest guide: Wiki vs. Quest helper* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1cbdpfy/optimal_quest_guide_wiki_vs_quest_helper/>
  - *Premade banktabs for quest items* — `runelite/runelite` GitHub Issue `#7059` (`2018-12-23`, date from GitHub comment snippet) — <https://github.com/runelite/runelite/issues/7059>
- **Player quotes:**
  > *"I too am super lazy and wish there was a efficient quest item list for at least 10-20 quests at a time, so annoying having to go back to the GE and pull up the wiki every time you start a new quest."* (`u26a5z`)
  > *"The optimal ironman on the quest helper is different from the optimal ironman quests wiki guide, one major thing is diaries seem to be way down on the runelite optimal order and they can be done way earlier for some useful things"* (`1cbdpfy`)
- **Our plugin coverage:** **Solved** by **Quest Route** (multi-quest `EVERYTHING YOU NEED` + `BY QUEST` item totals, `GrandExchangeOverlay` batch buy list, Ironman `ShopRouteOverlay` + `PickupsOverlay`, interleaved Achievement Diary routing, `BankTabLayout` / `BankNeedsOverlay`, and `Shortest Path` integration via `PluginMessage`).
- **Hub compliance:** **Allowed with precedent** for routing, GE overlay, and `PluginMessage` (`R06`, zero reflection). *Note:* `BankTabLayout`'s widget relocation + `setAction` is queued for `R24` compliance review in [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md) task #12.

#### 16. "Quest unlocked!" notifications on level-up & Ironman in-client to-do lists
- **Sources:**
  - *Runelite plugin idea "quest unlocked"* — `r/ironscape` (`unverified`, date omitted in search snippet; 34 upvotes) — <https://www.reddit.com/r/ironscape/comments/17qgisa/runelite_plugin_idea_quest_unlocked/>
  - *Anyone else keep a written/typed out To-Do List?* — `r/ironscape` (`unverified`, date omitted in search snippet; 182 upvotes / 115 comments) — <https://www.reddit.com/r/ironscape/comments/1n2w1yk/anyone_else_keep_a_writtentyped_out_todo_list/>
- **Player quotes:**
  > *"I'm thinking a notification if a levelup meets any quest requirement + another notification if a levelup completely unlocks a quest? ... Could also build into the plugin if you have just picked up an item needed for x quest aswell would be so useful for ironman"* (`17qgisa`)
  > *"Tbh, on main I never worried about a to-do list or took notes, but now that I am playing an Ironman for over a month I am constantly adding and removing things from the Runelite Notes tab."* (`1n2w1yk`)
- **Our plugin coverage:** **Mostly solved + Small feature gap** — **Quest Route** tracks live quest/item/pickup readiness, **Shopping Run** provides custom & quest-preset checklists with live bank/inventory check-off, and **Combat & Skilling Vitals** ships auto-tracking Goals. **Small feature gap:** add a concise *"Quest unlocked!"* / *"Quest skill req met!"* toast on `StatChanged` level-ups inside **Quest Route**.
- **Hub compliance:** **Allowed with precedent.** Pure client-side `StatChanged` + local quest table lookup (`R21`, local toast/chat only).

#### 17. "Better Wise Old Man" — highlighting quest items in your bank that are safe to drop
- **Sources:**
  - *Give me runelite plugin ideas* — `r/2007scape` (`unverified`, date omitted in search snippet; 76 upvotes / 321 comments) — <https://www.reddit.com/r/2007scape/comments/1cfzvzz/give_me_runelite_plugin_ideas/>
  - *Have a good idea for a RL plugin? I'll make it for you!* — `r/2007scape` (`unverified`, date omitted in search snippet; 567 upvotes / 1,001 comments) — <https://www.reddit.com/r/2007scape/comments/14f8q32/have_a_good_idea_for_a_rl_plugin_ill_make_it_for/>
  - *Runelite plugin for useless items* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/10541sw/runelite_plugin_for_useless_items/>
- **Player quotes:**
  > *"How about a Plugin that allows you to click any item in the game, and you can see which quests (if any) that item is needed for? If you have already completed the quest, it could be cleared. That way we can have a way to remove additional junk items sitting in the bank that we may never need. Wise old man is almost useless nowadays."* (`1cfzvzz`)
  > *"A better wise old man bank cleaner that shows quest items that are no longer needed"* (`14f8q32`)
- **Our plugin coverage:** **Small feature gap** across **Quest Route** + **Bank Views** — Quest Route already knows completed quests and remaining quest item needs; adding a read-only *"Quest Junk / Safe to Drop"* bank view or bank-slot badge is a high-demand, low-cost addition (echoed across three separate `r/2007scape` threads).
- **Hub compliance:** **Allowed with precedent.** Read-only bank/quest cross-reference like Hub's `Wasted Bank Space`; no auto-dropping or menu modification (`R24` safe).

---

### D. Pure & Restricted-Build Pain Points

#### 18. Accidental Defence/Attack XP ruining pures when hidden Attack Styles default on new weapons or defensive autocast
- **Sources:**
  - *ALL PURES BE AWARE. Runelite attack style ruined my PURES!!!!* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/140hnkn/all_pures_be_aware_runelite_attack_style_ruined/>
  - *I just gained 2 defence levels on my 1 defence pure from a bug* — `r/2007scape` (`unverified`, date omitted in search snippet; 2,646 upvotes / 445 comments) — <https://www.reddit.com/r/2007scape/comments/14oz74u/i_just_gained_2_defence_levels_on_my_1_defence/>
  - *Finally figured out how to train def on my iron* — `r/2007scape` (`unverified`, date omitted in search snippet; 1,590 upvotes / 237 comments) — <https://www.reddit.com/r/2007scape/comments/14f7515/finally_figured_out_how_to_train_def_on_my_iron/>
  - *Idea for a RuneLite plugin for restricted accounts. (Any devs?)* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/uw0m53/idea_for_a_runelite_plugin_for_restricted/>
- **Player quotes:**
  > *"Blocking attack styles on runelite only removes the styles from the menu. If you have not used a specific style of weapon before it will default to something, usually attack even if the button is invisible."* (`140hnkn`)
  > *"i just ruined my 1 def pure on accident by equiping a new weapon and it was automatically on def."* (`14oz74u`)
  > *"if you accidentally have the wrong one on (or a controlled weapon) it won't actually let you click attack."* (`uw0m53`)
- **Our plugin coverage:** **Solved (compliant ceiling)** by **Build Guard** (amber/red top-center banner, overlay, and red chat alert whenever the *selected* melee, Longrange, or defensive-autocast style threatens any per-skill cap/XP buffer or `no xp` rule — even when the style button is hidden — plus opt-in style hiding and party build-risk alerts).
- **Hub compliance:** **Restricted (`R23` / `R24`).** Build Guard's visual/chat warnings and opt-in combat-tab hiding are **Allowed with precedent** (matches core `Attack Styles`). Blocking the `Attack` click itself (`uw0m53`) is **FORBIDDEN** under `R23` (*No removing or deprioritising attack/cast options in PvP*) and `R24` (*No conditional menu entry removal*).

#### 19. Avoiding quests that reward unwanted Defence/Attack/Prayer XP on restricted builds
- **Source:**
  - *Quests and NPCs to avoid for 1 defence pures* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1gs6mde/quests_and_npcs_to_avoid_for_1_defence_pures/>
- **Player quote:**
  > *"was wondering if there are any new quests or changes to current ones regarding which ones give defence xp, also whether if monkey madness is safe now from ruining my pure or not. Is there a list of quests & activities to avoid I can check?"*
- **Our plugin coverage:** **Solved** by **Quest Route** + **Build Guard** (Quest Route's `Combat` tab & `BuildRulesOverlay` track combat XP ceilings, quest rewards, and XP lamps against your rules and send `PluginMessage("build-guard", "quest-lockouts", ...)` so Build Guard warns `one more level locks out <quest>`). **Small feature gap:** Build Guard's README notes it does not yet warn on XP lamps or accidental Prayer bone-burying (also requested in [`wsuqap`](https://www.reddit.com/r/2007scape/comments/wsuqap/the_recent_game_reset_reverted_my_attack_styles/)).
- **Hub compliance:** **Allowed with precedent.** `PluginMessage` (`R06`) + read-only overlay/chat warnings (`R24`). Do not block/remove bone-bury or lamp clicks in menus.

---

### E. Bounty Hunter, PvP & Player Comparison Pain Points

#### 20. Auto-looking up Bounty Hunter targets without manually typing RSNs mid-fight
- **Sources:**
  - *Look up player upon bounty target change using hiscore panel and/or player comparison overlay* — `runelite/runelite` GitHub Issue `#4173` (`unverified`, date omitted in search snippet) — <https://github.com/runelite/runelite/issues/4173>
  - *Just wondering... does anybody else look up EVERY single person they see?* — `r/2007scape` (`unverified`, date omitted in search snippet; 399 upvotes / 191 comments) — <https://www.reddit.com/r/2007scape/comments/1jaozmj/just_wondering_does_anybody_else_look_up_every/>
- **Player quotes:**
  > *"When being assigned a Bounty Hunter target, you must manually type in..."* (`#4173`)
  > *"I usually look at their LMS and Bounty Hunter kills."* (`1jaozmj`)
- **Our plugin coverage:** **Solved** by **BH Mate** + **Player Compare** + **Combat & Skilling Vitals** (BH Mate performs a single automatic RuneLite hiscores lookup when assigned a Bounty Hunter target, displays combat stats in the banner/sidebar, forwards the target name to **Player Compare**, and discards stats immediately when the target clears).
- **Hub compliance:** **Restricted — Allowed in narrow form (`R23`).** Single assigned/engaged target hiscores lookup via RuneLite `HiscoreClient` with zero disk/memory fight history matches core `Opponent Information` precedent. **Forbidden (`R23`):** storing opponent logs, scouting unengaged players, combat-bracket wilderness alarms (`1s5ku1g`), or PvP time-to-kill.

#### 21. Auto-selecting Ironman hiscores category & side-by-side friend/clan/group stat comparisons
- **Sources:**
  - *Automatically select correct account type in hiscores plugin for ironmen* — `runelite/runelite` GitHub Issue `#6729` (`unverified`, date omitted in search snippet) — <https://github.com/runelite/runelite/issues/6729>
  - *Why can't we get individual group ironmen rankings on Runelite?* — `r/ironscape` (`unverified`, date omitted in search snippet; 22 upvotes) — <https://www.reddit.com/r/ironscape/comments/14b2s5m/why_cant_we_get_individual_group_ironmen_rankings/>
  - *Kill Clog - PvM/Clog-Focused HiScores Plugin* — `r/2007scape` (`unverified`, date omitted in search snippet; 2,490 upvotes / 182 comments) — <https://www.reddit.com/r/2007scape/comments/1t12jl8/kill_clog_pvmclogfocused_hiscores_plugin/>
- **Player quotes:**
  > *"It'd be nice if when looking up any type of ironman (regular ironman, HCIM, or UIM) in the hiscores plugin, the plugin defaulted to the appropriate hiscores category for their account type."* (`#6729`)
  > *"I restarted Runelite to get the right click option, but it seems to have replaced WOM Lookup instead of just adding another option"* (`1t12jl8`)
- **Our plugin coverage:** **Solved** by **Player Compare** (`Auto` account-type detection, 2- or 3-player side-by-side comparison, Friends/Clan Leaderboard, Party/GIM Group tab with banked XP & *"Who benefits most?"* item ranking, non-destructive right-click *Compare* toggles, official Jagex hiscores only).
- **Hub compliance:** **Allowed with precedent.** Throttled official `HiscoreClient` (~1/s), explicit user click/selection only (never scans nearby players, `R23`), zero third-party HTTP (`R15` N/A).

---

### F. Bank Organization & Fast Regearing Pain Points

#### 22. Read-only virtual bank sorting (by value, alch, gear stats/BIS, or category) without scrambling real bank tabs
- **Sources:**
  - *What is on your Runelite plugin wishlist? Plugins that don't yet exist but you wish did.* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/1kqcnbm/what_is_on_your_runelite_plugin_wishlist_plugins/>
  - *What is a RuneLite plugin that you think other irons might be missing out on?* — `r/ironscape` (`unverified`, date omitted in search snippet; 91 upvotes) — <https://www.reddit.com/r/ironscape/comments/1axp0uz/what_is_a_runelite_plugin_that_you_think_other/>
  - *Bank value tracker?* — `r/2007scape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/2007scape/comments/12ki939/bank_value_tracker/>
- **Player quotes:**
  > *"Some kind of quick sort like Terraria, order tab by Item id, value, type, date deposited"* / *"a plugin that will organize my bank with some sort of preset options or filters i could use to tailor it how i want"* (`1kqcnbm`)
  > *"can help you find some of those weird niche gear options that might be your BIS for a certain quest or boss at your stage in the account"* (`1axp0uz`)
  > *"is there a Runelite plugin or some other way of tracking which items in your bank are changing value?"* (`12ki939`)
- **Our plugin coverage:** **Solved + Small feature gap** by **Bank Views** (8 read-only virtual views — Value Tiers, Alch Tiers, Jewellery, Setups, Food & Potions, Skill Setups, Custom Setups, and personal Best in Slot — on both personal Bank and GIM Group Storage, without moving real slots, plus Bank Tag Layout export). **Small feature gap:** over-time value delta / movers tracking (`12ki939`, already logged as `S3` in [`docs/plugin-audit.md`](../plugin-audit.md)).
- **Hub compliance:** **Restricted (`R13` / `R24`).** Server-side auto-sorting is **FORBIDDEN** (`R13`); read-only virtual views are the compliant path (subject to the `R24` `setAction` review in [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md) task #12).

#### 23. Regearing burnout ("50% of the time I avoid logging in because I cba to regear") & buying missing loadout supplies
- **Sources:**
  - *This is what id like to see added from this years gamejam* — `r/2007scape` (`unverified`, date omitted in search snippet; 2,210 upvotes / 316 comments) — <https://www.reddit.com/r/2007scape/comments/1sdw823/this_is_what_id_like_to_see_added_from_this_years/>
  - *my first runelite plugin, inventory setups picker, lets you view inventory setups in your bank and use keyboard shortcuts!* — `r/2007scape` (`unverified`, date omitted in search snippet; 272 upvotes / 91 comments) — <https://www.reddit.com/r/2007scape/comments/1wycan9/my_first_runelite_plugin_inventory_setups_picker/>
- **Player quotes:**
  > *"I'd say 50% of the time that I avoid logging in for a short session is because I cba to regear."* (`1sdw823`)
  > *"90% of my time on this god forsaken game is mindlessly clicking through my tabs and wondering if I have everything for SKILL X or ACTIVITY X... I really wish there was a 1-click button to equip and pull everything you need"* (`1wycan9`)
- **Our plugin coverage:** **Solved (compliant ceiling)** by **Return Sets** (**Lock Gear / Lock Inv** 28-slot + rune pouch snapshots, **READY TO RETURN / READY TO WITHDRAW / REGEAR SHORTFALL** banner with skulled 1-death cost, bank filter + withdraw-quantity badges + 28-slot guides, and a **Grand Exchange** missing-items search + `You need: X` offer badge).
- **Hub compliance:** **Restricted (`R13` / `R24`).** 1-click auto-withdraw/equip/GE-typing is **FORBIDDEN** (`R13` input automation / `R24` no autotyping). **Return Sets** stays strictly compliant (never types, withdraws, deposits, or equips).

---

### G. Net-New Plugin Ideas (Hub-Compliant) & Deliberately-Cut Traps

#### 24. Minimal hotkey stopwatch & Ironman / RPG item tooltips (general store buy price, degradable/set/spec info)
- **Sources:**
  - *What Runelite plugin do you wish existed?* — `r/2007scape` (`unverified`, date omitted in search snippet; 63 upvotes / 281 comments) — <https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/>
  - *Is there a RuneLite plugin to show the item cost at general stores?* — `r/ironscape` (`unverified`, date omitted in search snippet) — <https://www.reddit.com/r/ironscape/comments/1b0d6m1/is_there_a_runelite_plugin_to_show_the_item_cost/>
- **Player quotes:**
  > *"I've always wished there was a plugin that did literally one simple thing with zero bells, whistles, or frills: Allowed you to put a stopwatch on screen that can be paused or reset at any time with a hotkey. That's it. Just that."* (`1s5ku1g`)
  > *"Better tooltips. ... I'd love options to say if the item is tradable, if it's degradable, if it's part of a set, what it's special attack does, whether it possesses any unique properties, etc."* (`1s5ku1g`)
  > *"Rather than showing the GE pric3 is there a plugin that shows the general store buy price?"* (`1b0d6m1`)
- **Our plugin coverage:** **Net-new plugin ideas** (none of our 11 plugins currently covers these):
  1. **Hotkey Stopwatch** (or an optional compact manual timer in Combat & Skilling Vitals) — **Allowed**, zero rule conflict (`KeyListener` + `OverlayStyle`, clean unregister in `shutDown()` per `R21`).
  2. **Ironman / RPG Item Tooltips** (general-store buy/sell value, High Alch threshold highlight, tradeable/degradable/set/spec metadata from bundled static data) — **Allowed with precedent** (core `Item Stats` + Hub `Iron Value`, bundled data via `getResourceAsStream` per `R04`, zero HTTP).

### Frequently Requested Ideas We Must **NOT** Build (Hub Compliance Rejections)

| Player request (cited thread) | Why it is cut | Hub Rule / Limit |
| --- | --- | --- |
| *"A wilderness alarm that only alarms if someone is in your combat bracket"* ([`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/)) | Level-based PvP player highlighting / attackable range indicator | **Forbidden (`R23`)** |
| *"a plugin for GGs that highlights/makes it easier to see the falling debris in phase 2 and the lightning tiles in phase 3"* ([`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/)) | Boss projectile/hazard landing indicator & new high-end PvM boss plugin ban | **Forbidden (`R22`)** |
| *"sort the items in my inventory alphabetically or by value with the click of a button"* ([`meynsh`](https://www.reddit.com/r/2007scape/comments/meynsh/is_there_a_runelite_plugin_that_will_sort_my/)) / 1-click bank preset ([`1wycan9`](https://www.reddit.com/r/2007scape/comments/1wycan9/my_first_runelite_plugin_inventory_setups_picker/)) | Automated game inputs / server actions | **Forbidden (`R13` / `R24`)** |
| *"if you accidentally have the wrong [attack style] on ... it won't actually let you click attack"* ([`uw0m53`](https://www.reddit.com/r/2007scape/comments/uw0m53/idea_for_a_runelite_plugin_for_restricted/)) | Removing/deprioritising attack options or conditional menu removal | **Forbidden (`R23` / `R24`)** |
| *"rearrange the side panel tabs like inventory, prayer, equipped items, emotes"* ([`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/)) | Moving click zones for combat/inventory/equipment/prayer/spellbook tabs | **Forbidden (`R24`)** |
| *"hiding everything I can't pick up [as an Ironman]"* ([`17piahl`](https://www.reddit.com/r/ironscape/comments/17piahl/best_way_to_set_up_ground_items_runelite_plugin/), [`runelite#3801`](https://github.com/runelite/runelite/issues/3801)) | Game server does not send item ownership to the client for arbitrary ground items | **Client API limit** |

---

## 3. Positioning & Showcase Hooks (Player Language, Non-Ad Tone)

**Voice rules learned from 2026 Reddit reactions:**
- Skip em-dash marketing copy, buzzwords, and "game-changer" hype (`1mlarbu`).
- Lead with the exact annoyance players already complain about, show one clean screenshot/GIF, and state the three things RuneLite players check first: **100% free (no paywall)**, **no external server** (or strictly opt-in Discord webhook), and **perf-tested (`< 1 ms/tick`, no client freezes)**.

### GIM Utilities v2
1. **"Stop asking 'who has the dragon pickaxe?' in Discord — type `::find dpick` right in game."** (Directly mirrors [`171ixwt`](https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/): searches every teammate's bank, inv, worn gear, seed vault, rune pouch, and storage without alt-tabbing.)
2. **"Group Storage audit log + 'Since you last played' catch-up, with zero external website."** (Hits [`1sb02kc`](https://www.reddit.com/r/2007scape/comments/1sb02kc/lost_shadow_in_gim_storage/), [`15r57fu`](https://www.reddit.com/r/2007scape/comments/15r57fu/group_ironman_shared_storage_could_be_improved/), [`1b8do18`](https://www.reddit.com/r/ironscape/comments/1b8do18/anyone_heard_of_runelite_plugin_group_ironman/), and [`#87`](https://github.com/christoabrown/group-ironmen-tracker/issues/87): last 200 committed storage visits, 30-day drop/death/storage log with offline backfill, and zero 3rd-party server to go down or freeze your client.)
3. **"Runs over RuneLite's built-in Party — paste one group key and even teammates without the plugin still show up."** (Hits [`1b8do18`](https://www.reddit.com/r/ironscape/comments/1b8do18/anyone_heard_of_runelite_plugin_group_ironman/) and [`1s2q6bx`](https://www.reddit.com/r/2007scape/comments/1s2q6bx/runelite_flient_freezes_randomly_any_suggestions/) directly: no external account setup, no client freezes, opt-in Discord webhooks cleanly split into **Discord Runner** so exported configs never leak webhook URLs.)
4. **"Group shopping lists and 'who benefits most from this drop?' built right into your sidebar."** (Hits [`1r9rgmx`](https://www.reddit.com/r/ironscape/comments/1r9rgmx/updated_gim_google_docs/) via modular **Shopping Run** + **Player Compare** companions.)

### Combat & Skilling Vitals
1. **"One clean overlay instead of 15 mismatched single-purpose skilling and HP plugins."** (Hits bloatware/perf fatigue in [`1wfevb6`](https://www.reddit.com/r/2007scape/comments/1wfevb6/must_have_plugins_runelite/) and [`1w5o19g`](https://www.reddit.com/r/2007scape/comments/1w5o19g/introducing_bank_tag_folders/): one consistent look, `< 1 ms/tick` perf budget, replaces 45 overlapping Hub/built-in plugins.)
2. **"AFK alerts that actually hear you with game sound muted — and stop false-firing on animation resets."** (Hits [`1k72bgz`](https://www.reddit.com/r/2007scape/comments/1k72bgz/thinking_about_a_native_idle_notifier_more/), [`1kyuave`](https://www.reddit.com/r/2007scape/comments/1kyuave/foresters_campfire_update/), [`101wbhk`](https://www.reddit.com/r/2007scape/comments/101wbhk/runelite_idle_notifications_not_working/), and [`#18038`](https://github.com/runelite/runelite/discussions/18038): decoupled volume, custom WAVs/offline voice lines, repeating alarm that stops on your click, and stays quiet when banking or dropping.)
3. **"One umbrella counter for your log basket, fish barrel, coal bag, and essence pouches — plus a 20-minute AFK / Gemstone Crab clock."** (Hits [`1mnf2or`](https://www.reddit.com/r/2007scape/comments/1mnf2or/inventory_plugin/), [`1ap7l49`](https://www.reddit.com/r/2007scape/comments/1ap7l49/is_there_runelite_plugin_thats_specificly/), and [`1mjwthj`](https://www.reddit.com/r/2007scape/comments/1mjwthj/is_there_a_plugin_to_notify_you_every_10_minutes/).)
4. **"Know your exact casts left, max hit, and alch/skilling rate without juggling five sidebars."** (Hits [`vluvkp`](https://www.reddit.com/r/2007scape/comments/vluvkp/can_someone_make_a_runelite_plugin_that_shows_how/) and [`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/).)

### Quest Route
1. **"Batch your next 10–20 quests into one GE buy list or Ironman shop route instead of running back before every quest."** (Directly mirrors [`u26a5z`](https://www.reddit.com/r/2007scape/comments/u26a5z/quest_item_checklist/) and [`qsnszo`](https://www.reddit.com/r/2007scape/comments/qsnszo/is_there_a_runelite_plugin_or_list_that_shows_all/): pairs alongside Quest Helper — Quest Route plans the prep, Quest Helper runs the steps.)
2. **"Optimal quest order that actually weaves in early Achievement Diaries, pickups, and XP lamps."** (Hits [`1cbdpfy`](https://www.reddit.com/r/2007scape/comments/1cbdpfy/optimal_quest_guide_wiki_vs_quest_helper/) — the exact gap Ironmen complain about in Quest Helper's default optimal list.)
3. **"See every item you need across your planned quests right in your bank, with one-click Shortest Path routes to shops and drops."** (Hits [`runelite#7059`](https://github.com/runelite/runelite/issues/7059) and [`171ixwt`](https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/).)
4. **"Build-safe questing for pures and restricted accounts: see exact combat XP ceilings and quest lockouts before you turn in."** (Hits [`1gs6mde`](https://www.reddit.com/r/2007scape/comments/1gs6mde/quests_and_npcs_to_avoid_for_1_defence_pures/) and hands lockout alerts directly to **Build Guard** over `PluginMessage`.)
