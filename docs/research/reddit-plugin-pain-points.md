# Reddit & RuneLite GitHub Pain Points, GIM Frustrations & Plugin Requests

**Research date** 2026-12-11 · **Source check** 2026-12-15

**Scope** RUNELITE-843 · Public posts in `r/ironscape` and `r/2007scape`, RuneLite issues and discussions, and tracker issues.

---

## 0. How to read this report

- Each numbered item groups a player need with related requests. The findings are qualitative. Upvotes change and cannot measure demand across the player base.
- The player excerpts below were matched to the linked thread or GitHub issue. Reddit results exposed thread links, so use the ID and exact phrase to find a reply. Exact Reddit posting dates are marked `unverified` when unavailable. GitHub issue dates use the creation timestamp in UTC.
- Usernames and character names are omitted. The summaries, headings and proposed demos are editorial. A report about a freeze or lost item cannot establish the cause.
- Coverage means a documented feature in the linked revision. Hub availability, current builds and runtime behavior need a separate check. The [local Hub checklist](../runelite/hub-rules.md), [upstream restrictions](https://github.com/runelite/example-plugin/blob/master/AGENTS.md) and [rejected features](https://github.com/runelite/runelite/wiki/Rejected-or-Rolled-Back-Features) inform the recommendations. Only Hub maintainers can confirm acceptance.
- Documentation snapshots for the 11 plugins follow. Some repositories may require access.
  - [GIM Utilities](https://github.com/VinnyVanGogh/group-ironman-plugin/blob/e4529f71a189eadb060e80b2ee50c6d6309ea098/README.md) · [Shopping Run](https://github.com/VinnyVanGogh/group-shopping-plugin/blob/7d3d15beec7c5839055273612cd92dba4568ea02/README.md) · [Discord Runner](https://github.com/VinnyVanGogh/discord-runner-plugin/blob/4def1a0efadb12aaec69037a5720f27f53d4061f/README.md) · [Player Compare](https://github.com/VinnyVanGogh/player-compare-plugin/blob/17b036bd35d43ab622dfd114b679e3916b15d6d3/README.md)
  - [Combat & Skilling Vitals](https://github.com/VinnyVanGogh/combat-vitals-plugin/blob/44c4231ad2681bf03d31288d1048e50470c9ba66/docs/features.md) · [Skill Boosts](https://github.com/VinnyVanGogh/skill-boosts-plugin/blob/797903791d29af9b3dce038f56b1265d993e12d7/README.md) · [Quest Route](https://github.com/VinnyVanGogh/quest-route-plugin/blob/bcd6713a1f1ee23bf609548aac4c484b156539e0/README.md) · [Build Guard](https://github.com/VinnyVanGogh/build-guard-plugin/blob/cdcd3fa5561d44f70869088cb132c8740e1f6771/README.md)
  - [Bank Views](https://github.com/VinnyVanGogh/bank-views-plugin/blob/ca5a96ff08d8db7690d6fe1563bdcd42baeb0735/README.md) · [Return Sets](https://github.com/VinnyVanGogh/return-sets-plugin/blob/55b16f020911279aabc0f865fa008020c71cdfe6/README.md) · [BH Mate](https://github.com/VinnyVanGogh/bh-mate-plugin/blob/2a4ba1dcbf7403359b3a06b11cf75e855d2699e2/README.md)

---

## 1. Executive Summary: Portfolio Coverage at a Glance

The 24 findings each appear once below. The six exclusions in the final table are separate design constraints.

| Coverage bucket | Count | Items |
| --- | --- | --- |
| A documented match for the primary need | 12 | #1–3, #5–9, #15, #18, #21, #23 |
| Partial, open or restricted | 11 | #4, #10–14, #16–17, #19–20, #22 |
| New ideas to assess | 1 | #24 groups two suggestions, a stopwatch and richer item tooltips. |

### What to show players

Use a concrete example and explain its limits.

1. **Performance.** Show what happens on the client thread. A timing budget alone gives no guarantee against freezes (see #4).
2. **Trust.** Explain where group data travels, who must opt in and what an offline player can miss (#1–7). Check the [paid services guidance](donation-links-2026-11.md) before making claims about cost.
3. **Setup.** Show the first useful action and distinguish features in a source build from those installable on the Hub. See the [Combat & Skilling Vitals version note](https://github.com/VinnyVanGogh/combat-vitals-plugin/blob/44c4231ad2681bf03d31288d1048e50470c9ba66/README.md).

---

## 2. Concrete Pain Points & Plugin Requests (24 Cited Items)

### A. Group Ironman (GIM) Frustrations & Tracker Complaints

#### 1. Missing Group Storage audit log ("who took our mega-rare?") & unorganized shared storage
- **Sources:**
  - *Lost Shadow in GIM Storage* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1sb02kc/lost_shadow_in_gim_storage/>
  - *Group Ironman Shared Storage could be improved upon.* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/15r57fu/group_ironman_shared_storage_could_be_improved/>
- **Player quotes:**
  > “We logged in yesterday to find that our Shadow is missing.” (`1sb02kc`)
  >
  > “the GIM shared storage is just impossible to organize” (`15r57fu`)
- **Our plugin coverage:** **Documented match** in **GIM Utilities** (`Storage` tab collapsible **Changes** audit log of the last 200 committed saves + `Log` tab + Discord storage alerts via **Discord Runner**) and **Bank Views** (applies read-only grouped views directly to Group Storage).
- **Hub compliance:** **Allowed with precedent.** Reads local container saves and syncs only within the opted-in GIM roster via RuneLite `PartyService` (`R15` N/A for GIM core; `R23` no third-party crowdsourcing; `R24` manual party join). *Note:* Bank Views' grouped widget layout on `SharedBank` shares the existing `R24` `setAction` review tracked in [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md) task #12.

#### 2. Finding which teammate holds an item without alt-tabbing to a browser ("who has the dragon pickaxe?")
- **Sources:**
  - *Name a Runelite plugin you think more people should know about* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/>
  - *GIM bank sharing plugin?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1i5x2p5/gim_bank_sharing_plugin/>
- **Player quote:**
  > “You just go to the website groupiron.men and you see all of it in one place. Want to know which fucker has the dragon pickaxe?” (`171ixwt`)
- **Our plugin coverage:** **Documented match** in **GIM Utilities** (`Find` tab + in-chat `::find <item>` command with item shorthands and presets, searching every member's bank, inventory, worn gear, rune pouch, quiver, seed vault, log basket/fish barrel/coal bag, and group storage — entirely inside RuneLite).
- **Hub compliance:** **Allowed with precedent.** Local console chat output (`ChatMessageManager.queue`, `R24`), RuneLite `PartyService` only (no external server, no `R15` IP warning), opted-in GIM roster only (`R23`).

#### 3. External GIM website setup pain, trust hesitation, and third-party server/Hub outages (`groupiron.men`)
- **Sources:**
  - *Anyone heard of RuneLite Plugin "Group Ironman Tracker" / groupiron.men* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1b8do18/anyone_heard_of_runelite_plugin_group_ironman/>
  - *Plugin Missing and no Longer Working* — `christoabrown/group-ironmen-tracker` GitHub Issue `#84` (2026-05-13) — <https://github.com/christoabrown/group-ironmen-tracker/issues/84>
- **Player quotes:**
  > “Let me know if you've used it / think it's safe!” (`1b8do18`)
  >
  > “I installed the plugin on my client yesterday (5/12/2026)” (`#84`)

  May 12 is the installation date in the report. The issue was opened the following day.
- **Our plugin coverage:** **Documented match** in **GIM Utilities** (zero external website or account, 1-click **Create group key** → **Copy / Paste**, runs strictly over RuneLite's built-in `PartyService`; teammates without the plugin still appear on the Group tab using the in-game Group channel + public OSRS hiscores).
- **Hub compliance:** The player must initiate group sync. The [Party auto-join review](https://github.com/runelite/plugin-hub/pull/19833) illustrates the R24 limit.

#### 4. Client freezes reported while using a group tracker
- **Source:**
  - *Runelite flient freezes randomly - any suggestions?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1s2q6bx/runelite_flient_freezes_randomly_any_suggestions/>
- **Player quote:**
  > “I disabled and removed the GIM Tracker Plugin and has been running smoothly ever since.” (`1s2q6bx`)
- **Our plugin coverage:** **Open performance question.** GIM Utilities shares data over RuneLite Party. A different transport and a tick budget cannot establish whether a given client will freeze. Compare repeatable client workloads, including joins and reconnects, before making a performance claim.
- **Hub compliance:** Keep I/O off the client thread and measure event and UI work against R16 and R21.

#### 5. Missing in-client group drop log & catching up after offline teammates play
- **Sources:**
  - *Feature request: Drop log* — `christoabrown/group-ironmen-tracker` GitHub Issue `#87` (2026-09-26) — <https://github.com/christoabrown/group-ironmen-tracker/issues/87>
- **Player quote:**
  > “see what drops or collection logs my group members have gotten since i played last.” (`#87`)
- **Our plugin coverage:** **Documented match** in **GIM Utilities** (`Log` tab with *Since you last played* on top, 2,000 events / 30 days across restarts, automatic quiet backfill on sync join, and offline member snapshot retention) + **Discord Runner** (live embeds + daily digest).
- **Hub compliance:** **Allowed with precedent.** Local storage via `Filepath` API (`R02`); Discord calls isolated in opt-in **Discord Runner** (`R15` warning + `User-Agent`).

#### 6. Shared GIM grind/shopping plans & Group Storage valuation
- **Sources:**
  - *Updated GIM Google Docs?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1r9rgmx/updated_gim_google_docs/>
  - *Add support for group ironman storage to bank plugin's value feature* — `runelite/runelite` GitHub Issue `#14251` (2021-10-08) — <https://github.com/runelite/runelite/issues/14251>
- **Player quote:**
  > “nothing for writing your plans though.” (`1r9rgmx`)
- **Our plugin coverage:** **Documented match** in **Shopping Run** (shared solo/party shopping lists, item requests with *"I'll get it"* claims, quest presets, live group held counts, and *Path to* routing) + **GIM Utilities** (`Storage` & `Banks` total GE value) + **Bank Views** (Value/Alch tiers on Group Storage).
- **Hub compliance:** **Allowed with precedent.** Cross-plugin sync via `PluginMessage` (`R06`, zero reflection), RuneLite `PartyService` only (`R15` N/A), `long` price math (`R19`).

#### 7. Multi-channel Discord webhooks for GIM drops/clogs & webhook leaks when sharing RuneLite profiles
- **Sources:**
  - *Any plugins that work for sending collection log/loot drops from our group ironman chat to discord?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1mg1qa1/any_plugins_that_work_for_sending_collection/>
  - *Runescape-discord plug in/bot* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/17cgwp1/runescapediscord_plug_inbot/>
  - *Dink Plugin Issue.* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1t3rm6t/dink_plugin_issue/>
- **Player quotes:**
  > “We got one that works at logging all of our group ironman messages to discord but would really like the loot/log slot one working!” (`1mg1qa1`)
  >
  > “Do you also know if you can insert more than one weebhook (to different textchannels) in the same plug-in?” (`17cgwp1`)
  >
  > “it shows up in the discord wich he isnt apart of” (`1t3rm6t`)
- **Our plugin coverage:** **Documented match.** Discord Runner routes events from GIM Utilities to configured webhooks. For profile sharing, verify the specific export path with dummy endpoints before distributing a profile. A complete RuneLite profile can include data beyond a plugin export.
- **Hub compliance:** **Allowed with precedent.** Opt-in `Post to Discord` default `false`, `R15` IP warning + custom `User-Agent`, official Discord webhook domains only, local screenshots via `DrawManager` (`R13`), `PluginMessage` contract (`R06`).

---

### B. Skilling, AFK, Idle Alerts & Boosts Pain Points

#### 8. Core Idle Notifier lags on long animations or false-triggers on animation resets (Campfires, WC, MLM)
- **Sources:**
  - *Forester's Campfire Update* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1kyuave/foresters_campfire_update/>
  - *Runelite idle notifications not working.* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/101wbhk/runelite_idle_notifications_not_working/>
  - *Mining idle alert not working in runelite* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/jqypj2/mining_idle_alert_not_working_in_runelite/>
- **Player quotes:**
  > “My runelite idle notifier plugin takes ages to notify me because the long animations means that technically my character isn't idle.” (`1kyuave`)
  >
  > “when idle animation is checked, you get a notification when the animation resets. For example when mining and the vein is still active but the animation starts over, which is annoying.” (`101wbhk`)
- **Our plugin coverage:** **Documented match** in **Combat & Skilling Vitals** (activity-aware stopped-gathering, spot-moved, and Make-X alerts with remaining-input ETAs that stay quiet when walking off, banking, or dropping; full MLM/rock timers in `RUNELITE-461`).
- **Hub compliance:** **Allowed with precedent.** Matches core `Idle Notifier`, `Mining`, `Motherlode Mine`, and `Woodcutting` (`R21` event-driven tracking).

#### 9. Rigid OS-level notifications — wanting custom audio alerts that work with game sound muted
- **Sources:**
  - *Thinking About a Native Idle Notifier: More questions from Gengis* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1k72bgz/thinking_about_a_native_idle_notifier_more/>
  - *Name a Runelite plugin you think more people should know about* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/>
  - *IdleNotifications Custom Sound Selection* — `runelite/runelite` GitHub Discussion `#18038` (2024-07-14) — <https://github.com/runelite/runelite/discussions/18038>
- **Player quote:**
  > “the notification sound to be separate from game audio so you can still hear it with the game muted.” (`1k72bgz`)
- **Our plugin coverage:** **Documented match** in **Combat & Skilling Vitals** (3 synthesized sound packs, offline Kokoro voice lines, user custom WAVs, repeating alarms that stop on click/key/XP, sidebar mute, and volume decoupled from game audio).
- **Hub compliance:** **Allowed with precedent.** Uses `@Inject AudioPlayer` (`R01`, zero `javax.sound`), `Filepath` API (`R02`), `getResourceAsStream` (`R04`), and Apache-2.0 Kokoro voice files (`R17`).

#### 10. AFK combat 20-minute auto-retaliate cutoff & Gemstone Crab AFK logout traps
- **Sources:**
  - *Is there runelite plugin thats specificly notifies you when your auto-retaliate starts idling? (nmz)* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1ap7l49/is_there_runelite_plugin_thats_specificly/>
  - *Is there a plugin to notify you every 10 minutes? (for afking crab).* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1mjwthj/is_there_a_plugin_to_notify_you_every_10_minutes/>
  - *Idle Notifier does not notify when auto-retaliate stops after 20 minutes afk* — `runelite/runelite` GitHub Issue `#17863` (2024-05-19) — <https://github.com/runelite/runelite/issues/17863>
- **Player quote:**
  > “I can't seem to get idle notifier to work specifically in situations like NMZ or splashing where i'm still being attacked but not retaliating back.” (`1ap7l49`)
- **Our plugin coverage:** **Solved + Small feature gap** in **Combat & Skilling Vitals** — Splashing mode (20-minute no-input warning + logout/casting clock), Gemstone Crab mode (HP %, burrow countdown, shell timer, cave arrow/outline, chime alerts), and NPC Aggression 10-minute timer are built. **Small feature gap:** expose the 20-minute auto-retaliate warning generically for melee/NMZ AFK combat outside splashing.
- **Hub compliance:** **Allowed with precedent.** Local client timer only; no input automation (`R13`), no high-end PvM boss mechanics (`R22`; `gemstone-crab-timer` & `gemstone-crab-alert` are live Hub precedents).

#### 11. Single umbrella plugin for skilling containers & full-inventory tracking
- **Sources:**
  - *Inventory Plugin* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1mnf2or/inventory_plugin/>
  - *Plug-in for full inventory?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1auvbbo/plugin_for_full_inventory/>
- **Player quote:**
  > “Is there a plugin that shows the space used/available for items like the log basket and bow string spool” (`1mnf2or`)
- **Our plugin coverage:** **Solved + Small feature gap** in **Combat & Skilling Vitals** — already unifies log/forestry basket, fish/fish sack barrel, coal bag, essence pouches, two-colour open-container side pillar, and full-inventory alerts. **Small feature gap:** add bow string spool (plus plank sack / herb sack if token budget allows under `R05`).
- **Hub compliance:** **Allowed with precedent.** Local varbit/chat/inventory tracking; Hub precedents `fish-barrel`, `log-basket`, `coal-bag-plugin`, `essence-pouch-tracking`.

#### 12. Unified Runecrafting tracker (GOTR, ZMI, traditional altars) & Magic alch session counter
- **Sources:**
  - *What Runelite plugin do you wish existed?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/>
  - *Can someone make a Runelite plugin that shows how many alchs I've done?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/vluvkp/can_someone_make_a_runelite_plugin_that_shows_how/>
- **Player quotes:**
  > “Something that accurately tracks runes crafted over GOTR, ZMI, and traditional crafting.” (`1s5ku1g`)
  >
  > “how many you're doing per hour” (`vluvkp`)
- **Our plugin coverage:** **Solved (alchs/Magic badge) + In-progress gap (RC suite)** in **Combat & Skilling Vitals** — Magic skilling badge already tracks skilling-spell session counts, actions/h, and remaining inputs/ETA; full GOTR/ZMI/traditional Runecrafting suite is queued in `RUNELITE-467` / `RUNELITE-559`.
- **Hub compliance:** **Allowed with precedent** for rune/lap/alch counting (`R21`). **Restricted (`R22`/`R24`):** never include GOTR "autopilot" input or ZMI automatic optimal-tile solvers.

#### 13. Hating spicy stew RNG & hunting the wiki for the best non-random skill boost
- **Sources:**
  - *Stews freaking suck.* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/17dy577/stews_freaking_suck/>
  - *How the fuck do you spicy stew boost?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1w3qnow/how_the_fuck_do_you_spicy_stew_boost/>
- **Player quotes:**
  > “I just tried to get a +5 boost 48 times and didn't get it.” (`17dy577`)
  >
  > “What happens is the Runelite timer and the actual stat boost timer desynchronise because it resets on Runelite when you drink another sip but the timer in game continues from the first boost.” (`1w3qnow`)
- **Our plugin coverage:** **Solved + Small feature gap** — **Skill Boosts** lists every temporary boost across all 24 skills, tags what you **Have / Can make / Can obtain**, ranks **deterministic boosts ahead of random stews**, and answers `best-for` over `PluginMessage`. **Combat & Skilling Vitals** carries the Preserve-aware boost drain timer. **Small feature gap:** verify CV's boost drain timer does not reset on secondary sips when a stat-drain cycle is already active (`1w3qnow`).
- **Hub compliance:** **Allowed with precedent.** Bundled static `boosts.json` via `getResourceAsStream` (`R04`), zero network calls (`R15` N/A), `PluginMessage` only (`R06`).

#### 14. Direct Varlamore Wealthy Citizen & House Thieving alerts (without Chat Notifications hacks)
- **Sources:**
  - *Anyway to setup an alert when a Wealthy Citizen is distracted in Runelite?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1bm07zo/anyway_to_setup_an_alert_when_a_wealthy_citizen/>
  - *Tip for people doing the new thieving activities AFK on Runelite* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1bju2i5/tip_for_people_doing_the_new_thieving_activities/>
- **Player quote:**
  > “I'm aware there is a notification in chat, it would just be great if there was a more direct alert.” (`1bm07zo`)
- **Our plugin coverage:** **In-progress gap** in **Combat & Skilling Vitals** — tracked in `RUNELITE-464` (Thieving parity replacing `varlamore-house-thieving`, `rogues-den`, and `Pyramid Plunder`).
- **Hub compliance:** **Allowed with precedent.** Hub plugin `varlamore-house-thieving` is accepted (MIT licensed — credit in `THIRD_PARTY_NOTICES.md` if any code is reused per `R17`). Never modify Blackjacking menus (`R24`).

---

### C. Quest Routing, Ironman Prep & Bank Quest-Junk Pain Points

#### 15. Multi-quest batch item lists, pre-made quest bank tabs, and Ironman optimal order with early diaries
- **Sources:**
  - *Quest Item Checklist?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/u26a5z/quest_item_checklist/>
  - *Optimal quest guide: Wiki vs. Quest helper* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1cbdpfy/optimal_quest_guide_wiki_vs_quest_helper/>
  - *Premade banktabs for quest items* — `runelite/runelite` GitHub Issue `#7059` (2018-12-23) — <https://github.com/runelite/runelite/issues/7059>
- **Player quotes:**
  > “I too am super lazy and wish there was a efficient quest item list for at least 10-20 quests at a time, so annoying having to go back to the GE and pull up the wiki every time you start a new quest.” (`u26a5z`)
  >
  > “The optimal ironman on the quest helper is different from the optimal ironman quests wiki guide, one major thing is diaries seem to be way down on the runelite optimal order and they can be done way earlier for some useful things” (`1cbdpfy`)
- **Our plugin coverage:** **Documented match** in **Quest Route** (multi-quest `EVERYTHING YOU NEED` + `BY QUEST` item totals, `GrandExchangeOverlay` batch buy list, Ironman `ShopRouteOverlay` + `PickupsOverlay`, interleaved Achievement Diary routing, `BankTabLayout` / `BankNeedsOverlay`, and `Shortest Path` integration via `PluginMessage`).
- **Hub compliance:** **Allowed with precedent** for routing, GE overlay, and `PluginMessage` (`R06`, zero reflection). *Note:* `BankTabLayout`'s widget relocation + `setAction` is queued for `R24` compliance review in [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md) task #12.

#### 16. "Quest unlocked!" notifications on level-up & Ironman in-client to-do lists
- **Sources:**
  - *Runelite plugin idea "quest unlocked"* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/17qgisa/runelite_plugin_idea_quest_unlocked/>
  - *Anyone else keep a written/typed out To-Do List?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1n2w1yk/anyone_else_keep_a_writtentyped_out_todo_list/>
- **Player quotes:**
  > “a notification if a levelup meets any quest requirement” (`17qgisa`)
  >
  > “Tbh, on main I never worried about a to-do list or took notes, but now that I am playing an Ironman for over a month I am constantly adding and removing things from the Runelite Notes tab.” (`1n2w1yk`)
- **Our plugin coverage:** **Mostly solved + Small feature gap** — **Quest Route** tracks live quest/item/pickup readiness, **Shopping Run** provides custom & quest-preset checklists with live bank/inventory check-off, and **Combat & Skilling Vitals** ships auto-tracking Goals. **Small feature gap:** add a concise *"Quest unlocked!"* / *"Quest skill req met!"* toast on `StatChanged` level-ups inside **Quest Route**.
- **Hub compliance:** **Allowed with precedent.** Pure client-side `StatChanged` + local quest table lookup (`R21`, local toast/chat only).

#### 17. "Better Wise Old Man" — highlighting quest items in your bank that are safe to drop
- **Sources:**
  - *Give me runelite plugin ideas* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1cfzvzz/give_me_runelite_plugin_ideas/>
  - *Have a good idea for a RL plugin? I'll make it for you!* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/14f8q32/have_a_good_idea_for_a_rl_plugin_ill_make_it_for/>
  - *Runelite plugin for useless items* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/10541sw/runelite_plugin_for_useless_items/>
- **Player quotes:**
  > “you can see which quests (if any) that item is needed for?” (`1cfzvzz`)
  >
  > “A better wise old man bank cleaner that shows quest items that are no longer needed” (`14f8q32`)
- **Our plugin coverage:** **Open.** Quest Route can show items required by the chosen route. A general safe-to-drop recommendation in Quest Route or Bank Views would also have to account for remaining uses outside that route.
- **Hub compliance:** **Allowed with precedent.** Read-only bank/quest cross-reference like Hub's `Wasted Bank Space`; no auto-dropping or menu modification (`R24` safe).

---

### D. Pure & Restricted-Build Pain Points

#### 18. Accidental Defence/Attack XP ruining pures when hidden Attack Styles default on new weapons or defensive autocast
- **Sources:**
  - *ALL PURES BE AWARE. Runelite attack style ruined my PURES!!!!* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/140hnkn/all_pures_be_aware_runelite_attack_style_ruined/>
  - *I just gained 2 defence levels on my 1 defence pure from a bug* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/14oz74u/i_just_gained_2_defence_levels_on_my_1_defence/>
  - *Finally figured out how to train def on my iron* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/14f7515/finally_figured_out_how_to_train_def_on_my_iron/>
  - *Idea for a RuneLite plugin for restricted accounts. (Any devs?)* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/uw0m53/idea_for_a_runelite_plugin_for_restricted/>
- **Player quotes:**
  > “Blocking attack styles on runelite only removes the styles from the menu. If you have not used a specific style of weapon before it will default to something, usually attack even if the button is invisible.” (`140hnkn`)
  >
  > “how have I gained 2 defence levels?” (`14oz74u`)
  >
  > “if you accidentally have the wrong one on (or a controlled weapon) it won’t actually let you click attack.” (`uw0m53`)
- **Our plugin coverage:** **Documented match** in **Build Guard** (amber/red top-center banner, overlay, and red chat alert whenever the *selected* melee, Longrange, or defensive-autocast style threatens any per-skill cap/XP buffer or `no xp` rule — even when the style button is hidden — plus opt-in style hiding and party build-risk alerts).
- **Hub compliance:** **Restricted (`R23` / `R24`).** Build Guard's visual/chat warnings and opt-in combat-tab hiding are **Allowed with precedent** (matches core `Attack Styles`). Blocking the `Attack` click itself (`uw0m53`) is **FORBIDDEN** under `R23` (*No removing or deprioritising attack/cast options in PvP*) and `R24` (*No conditional menu entry removal*).

#### 19. Avoiding quests that reward unwanted Defence/Attack/Prayer XP on restricted builds
- **Source:**
  - *Quests and NPCs to avoid for 1 defence pures* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1gs6mde/quests_and_npcs_to_avoid_for_1_defence_pures/>
- **Player quote:**
  > “was wondering if there are any new quests or changes to current ones regarding which ones give defence xp, also whether if monkey madness is safe now from ruining my pure or not. Is there a list of quests & activities to avoid I can check?” (`1gs6mde`)
- **Our plugin coverage:** **Partial.** Quest Route checks combat XP limits and sends quest lockout information to Build Guard. The [lockout receiver](https://github.com/VinnyVanGogh/build-guard-plugin/blob/cdcd3fa5561d44f70869088cb132c8740e1f6771/README.md) covers quest warnings. Separate warnings for spending XP lamps and burying bones are unverified and remain open.
- **Hub compliance:** **Allowed with precedent.** `PluginMessage` (`R06`) + read-only overlay/chat warnings (`R24`). Do not block/remove bone-bury or lamp clicks in menus.

---

### E. Bounty Hunter, PvP & Player Comparison Pain Points

#### 20. Auto-looking up Bounty Hunter targets without manually typing RSNs mid-fight
- **Sources:**
  - *Look up player upon bounty target change using hiscore panel and/or player comparison overlay* — `runelite/runelite` GitHub Issue `#4173` (2018-07-05) — <https://github.com/runelite/runelite/issues/4173>
  - *Just wondering... does anybody else look up EVERY single person they see?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1jaozmj/just_wondering_does_anybody_else_look_up_every/>
- **Player quotes:**
  > “you must manually type in their name” (`#4173`)
  >
  > “I usually look at their LMS and Bounty Hunter kills.” (`1jaozmj`)
- **Our plugin coverage:** **Restricted and unresolved.** The [BH Mate target lookup setting](https://github.com/VinnyVanGogh/bh-mate-plugin/blob/2a4ba1dcbf7403359b3a06b11cf75e855d2699e2/README.md) describes a lookup on assignment. A target can be assigned before combat. The request in [RuneLite #4173](https://github.com/runelite/runelite/issues/4173) asks to see stats before a fight and does not establish approval. Leave assignment-only lookup and forwarding to a comparison panel out of the showcase.
- **Hub compliance:** [R23](../runelite/hub-rules.md#L124) limits automatic opponent lookup to the single currently engaged opponent through `HiscoreManager`. Its `HiscoreClient` example concerns the player’s own GIM roster. Applying that example to an assigned opponent would enable scouting. Require implementation evidence of the engagement check or an explicit maintainer exception before reporting coverage.

#### 21. Auto-selecting Ironman hiscores category & side-by-side friend/clan/group stat comparisons
- **Sources:**
  - *Automatically select correct account type in hiscores plugin for ironmen* — `runelite/runelite` GitHub Issue `#6729` (2018-11-28) — <https://github.com/runelite/runelite/issues/6729>
  - *Why can't we get individual group ironmen rankings on Runelite?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/14b2s5m/why_cant_we_get_individual_group_ironmen_rankings/>
  - *Kill Clog - PvM/Clog-Focused HiScores Plugin* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1t12jl8/kill_clog_pvmclogfocused_hiscores_plugin/>
- **Player quotes:**
  > “the plugin defaulted to the appropriate hiscores” (`#6729`)
  >
  > “I restarted Runelite to get the right click option, but it seems to have replaced WOM Lookup instead of just adding another option” (`1t12jl8`)
- **Our plugin coverage:** **Documented match** in **Player Compare** (`Auto` account-type detection, 2- or 3-player side-by-side comparison, Friends/Clan Leaderboard, Party/GIM Group tab with banked XP & *"Who benefits most?"* item ranking, non-destructive right-click *Compare* toggles, official Jagex hiscores only).
- **Hub compliance:** **Allowed with precedent.** Throttled official `HiscoreClient` (~1/s), explicit user click/selection only (never scans nearby players, `R23`), zero third-party HTTP (`R15` N/A).

---

### F. Bank Organization & Fast Regearing Pain Points

#### 22. Read-only virtual bank sorting (by value, alch, gear stats/BIS, or category) without scrambling real bank tabs
- **Sources:**
  - *Deleted post, comments on bank organization* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1kqcnbm/what_is_on_your_runelite_plugin_wishlist_plugins/>
  - *What is a RuneLite plugin that you think other irons might be missing out on?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1axp0uz/what_is_a_runelite_plugin_that_you_think_other/>
  - *Bank value tracker?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/12ki939/bank_value_tracker/>
- **Player quotes:**
  > “Some kind of quick sort like Terraria, order tab by Item id, value, type, date deposited” (`1kqcnbm`)
  >
  > “can help you find some of those weird niche gear options that might be your BIS for a certain quest or boss at your stage in the account” (`1axp0uz`)
  >
  > “is there a Runelite plugin or some other way of tracking which items in your bank are changing value?” (`12ki939`)
- **Our plugin coverage:** **Partial.** Bank Views groups the current bank or group storage into read-only views without moving slots. It does not track price changes over time. [S3 in the plugin audit](../plugin-audit.md#L133) tracks that request.
- **Hub compliance:** **Restricted (`R13` / `R24`).** Server-side auto-sorting is **FORBIDDEN** (`R13`); read-only virtual views are the compliant path (subject to the `R24` `setAction` review in [`docs/bank-overlap-plan.md`](../bank-overlap-plan.md) task #12).

#### 23. Regearing burnout ("50% of the time I avoid logging in because I cba to regear") & buying missing loadout supplies
- **Sources:**
  - *This is what id like to see added from this years gamejam* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1sdw823/this_is_what_id_like_to_see_added_from_this_years/>
  - *my first runelite plugin, inventory setups picker, lets you view inventory setups in your bank and use keyboard shortcuts!* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1wycan9/my_first_runelite_plugin_inventory_setups_picker/>
- **Player quotes:**
  > “I'd say 50% of the time that I avoid logging in for a short session is because I cba to regear.” (`1sdw823`)
  >
  > “mindlessly clicking through my tabs and wondering if I have everything” (`1wycan9`)
- **Our plugin coverage:** **Documented match** in **Return Sets** (**Lock Gear / Lock Inv** 28-slot + rune pouch snapshots, **READY TO RETURN / READY TO WITHDRAW / REGEAR SHORTFALL** banner with skulled 1-death cost, bank filter + withdraw-quantity badges + 28-slot guides, and a **Grand Exchange** missing-items search + `You need: X` offer badge).
- **Hub compliance:** **Restricted** by R13 and R24. Keep purchase, withdrawal and equipment changes manual. Never type in the GE on the player’s behalf.

---

### G. Ideas to assess and features to exclude

#### 24. Minimal hotkey stopwatch & Ironman / RPG item tooltips (general store buy price, degradable/set/spec info)
- **Sources:**
  - *What Runelite plugin do you wish existed?* — `r/2007scape` (date `unverified`) — <https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/>
  - *Is there a RuneLite plugin to show the item cost at general stores?* — `r/ironscape` (date `unverified`) — <https://www.reddit.com/r/ironscape/comments/1b0d6m1/is_there_a_runelite_plugin_to_show_the_item_cost/>
- **Player quotes:**
  > “put a stopwatch on screen that can be paused or reset at any time with a hotkey.” (`1s5ku1g`)
  >
  > “if the item is tradable, if it’s degradable, if it’s part of a set” (`1s5ku1g`)
  >
  > “Rather than showing the GE pric3 is there a plugin that shows the general store buy price?” (`1b0d6m1`)
- **Our plugin coverage:** **Net-new plugin ideas** (none of our 11 plugins currently covers these):
  1. **Hotkey stopwatch.** Evaluate a manual start, pause and reset control. Check listener and overlay cleanup against R21.
  2. **Item tooltips.** Compare with core Item Stats before adding general-store prices or set information. Check static data loading against R04 and avoid recording player activity.

### Six exclusions and limits

| Player request (cited thread) | Why it is cut | Hub Rule / Limit |
| --- | --- | --- |
| Alert when a player is in attack range ([`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/)) | Level-based PvP player highlighting / attackable range indicator | **Forbidden (`R23`)** |
| Predict boss hazards ([`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/)) | Boss projectile/hazard landing indicator & new high-end PvM boss plugin ban | **Forbidden (`R22`)** |
| Sort real inventory slots automatically ([`meynsh`](https://www.reddit.com/r/2007scape/comments/meynsh/is_there_a_runelite_plugin_that_will_sort_my/)) / 1-click bank preset ([`1wycan9`](https://www.reddit.com/r/2007scape/comments/1wycan9/my_first_runelite_plugin_inventory_setups_picker/)) | Automated game inputs / server actions | **Forbidden (`R13` / `R24`)** |
| Block attack clicks for a selected style ([`uw0m53`](https://www.reddit.com/r/2007scape/comments/uw0m53/idea_for_a_runelite_plugin_for_restricted/)) | Removing/deprioritising attack options or conditional menu removal | **Forbidden (`R23` / `R24`)** |
| Move combat and inventory controls ([`1s5ku1g`](https://www.reddit.com/r/2007scape/comments/1s5ku1g/what_runelite_plugin_do_you_wish_existed/)) | Moving click zones for combat/inventory/equipment/prayer/spellbook tabs | **Forbidden (`R24`)** |
| Hide every item an Ironman cannot pick up ([`17piahl`](https://www.reddit.com/r/ironscape/comments/17piahl/best_way_to_set_up_ground_items_runelite_plugin/), [`runelite#3801`](https://github.com/runelite/runelite/issues/3801)) | Game server does not send item ownership to the client for arbitrary ground items | **Client API limit** |

---

## 3. Positioning & Showcase Hooks

Each linked excerpt is player language from the corresponding finding. The demo ideas are our own. Verify them on the build being shown and use fictional account data.

### GIM Utilities v2

| Player excerpt | Proposed demo |
| --- | --- |
| [“shared storage is just impossible to organize”](https://www.reddit.com/r/2007scape/comments/15r57fu/group_ironman_shared_storage_could_be_improved/) | Show a change between two saved visits. Explain which visits the log can see. |
| [“has the dragon pickaxe?”](https://www.reddit.com/r/2007scape/comments/171ixwt/name_a_runelite_plugin_you_think_more_people/) | Search for an item and distinguish a shared bank snapshot from a current location. |
| [“since i played last”](https://github.com/christoabrown/group-ironmen-tracker/issues/87) | Show a catch-up view for two opted-in teammates and explain gaps in reporting. |

### Combat & Skilling Vitals

| Player excerpt | Proposed demo |
| --- | --- |
| [“takes ages to notify me”](https://www.reddit.com/r/2007scape/comments/1kyuave/foresters_campfire_update/) | Time an alert after the final log burns. Report the setup and the observed delay. |
| [“you get a notification when the animation resets”](https://www.reddit.com/r/2007scape/comments/101wbhk/runelite_idle_notifications_not_working/) | Replay an active mining cycle next to a genuinely idle one. |
| [“hear it with the game muted”](https://www.reddit.com/r/2007scape/comments/1k72bgz/thinking_about_a_native_idle_notifier_more/) | Demonstrate the alert with game audio muted and identify the build used. |

### Quest Route

| Player excerpt | Proposed demo |
| --- | --- |
| [“at least 10-20 quests at a time”](https://www.reddit.com/r/2007scape/comments/u26a5z/quest_item_checklist/) | Select a small route and show one combined shopping list. |
| [“diaries seem to be way down on the runelite optimal order”](https://www.reddit.com/r/2007scape/comments/1cbdpfy/optimal_quest_guide_wiki_vs_quest_helper/) | Show where a useful diary fits in the planned route. |
| [“quest items that are no longer needed”](https://www.reddit.com/r/2007scape/comments/14f8q32/have_a_good_idea_for_a_rl_plugin_ill_make_it_for/) | Show item requirements for unfinished quests. Explain why a safe-to-drop verdict remains open. |
