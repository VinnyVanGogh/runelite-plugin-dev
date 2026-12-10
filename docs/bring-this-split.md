# Plan: split "Bring this" out of GIM Utilities into its own plugin

**Task:** RUNELITE-633 (`task-d2a5c9a5`). **Status:** plan for Board review. Nothing is built. **Date:** 2026-12-01.

Board, 2026-12-01: "we should probably split this like we did player compare and shopping." A friend also
asked for a big salve amulet reminder when a Slayer task is undead.

This follows the two earlier splits, whose contracts are the template for this one:

- `player-compare-plugin/docs/contracts/player-compare-group-v1.md` (GIM stays a thin caller, hands over a snapshot)
- `group-shopping-plugin/docs/contracts/group-shopping-v2.md` (the new plugin owns state and its own party sync,
  works solo, GIM is a caller only, one-time import from GIM)

Both live under `~/Documents/dev/runelite_plugins/10-plugins-owned/`. Facts about GIM below were read from
`group-ironman-plugin` at `5188793` (main). Anything not read from code or a live source is marked **unverified**.

## 1. Research summary

### Existing work

- GIM already ships "Bring this" (README "Gear" bullet): `GearChecks.java` (318 lines, pure logic, table of 10 rules),
  `GearTab.java` (192 lines, Swing), `GearChecksTest.java`, and wiring in `GroupService` (`gearView`, `gearItem`,
  `here` region at the tab-pick) and `GroupIronmanPlugin` (`gearItem` action, `view.gear`).
- Origin: `RUNELITE-180` / `task-d59d6dad` ("bring this" gear checks for bosses, revs, raids), listed in
  `docs/research/gim-competitor-comparison.md` rows 215 and 292 of the GIM repo.
- No task, PR or branch for a separate Bring This plugin exists (StayPoint task search for "bring", legacy and done
  included, 2026-12-01). Related open work that **this plan changes the plan for**:

| Task | State | What it is | What the split does to it |
|---|---|---|---|
| `task-468b3fd7` / RUNELITE-516 | blocked, **PR #144 open, unmerged**, head `9222593` | Editable "Bring this" lists: `GearBook.java` (12 KB), `GearChecks.java` grows 318 to 785 lines, `GearTab.java` 192 to 559, `GearIcons`, any-of kinds, skips, custom rules, "Make shopping list". Blocked by the **R05 token budget**: plugin ~274.5k vs 200k limit; removing the gear feature saves only ~8.6k. | Its gear files are the real thing to port, not main's 318-line version. Do **not** merge #144 into GIM and then port. See section 7. |
| `task-32b84d25` / RUNELITE-553 | backlog, blocked behind R05 | Opt-in share of custom gear lists with the group (new party message, read-only received lists, "Copy to my lists"). | Moves to Bring This, built on Bring This's own party sync (section 6). Close it in GIM as superseded when the build task exists. |
| `task-88f030d0` / RUNELITE-632 | in progress | GIM Group page shows shopping lists, **Bring this** and group compare through the companions. Its wording says "GIM's existing Gear logic, reused". | Must call Bring This instead (section 4, `status`), so GIM can delete the gear code. Tell that run before it hardens on `GearChecks`. |
| `task-d59d6dad` / RUNELITE-180 | backlog | Original "bring this" feature. | Delivered by GIM today; close as done. |
| RUNELITE-362 | referenced on #144, not read here | "The plugin split" that is meant to fix R05. | This is that split, for the Gear feature. Unverified: read RUNELITE-362 before the build and attach this plan. |

Because #144 is unmerged, **the "Code map" below is main (`5188793`)**; the editable-list pieces are listed in the
next table from the PR branch (read with `git show origin/staypoint/task-468b3fd7:<path>`).

### Code map (GIM, what the split touches)

| Piece | File | Notes |
|---|---|---|
| Rule table and matching | `GearChecks.java` | `RULES` (revs, vorkath, zulrah, barrows, cox, tob, toa, slayer-fire, slayer-gargoyle, slayer-banshee), `forRegion`, `matches` (name match with dose suffix), `check`, `holders`. Pure logic, no RuneLite imports. Ports as is. |
| Tab | `GearTab.java` | Region pick on entry, picker, OK / Equip / Missing rows, "Request from group" / "Add to shopping". Ports with `GroupIronmanPanel.heading/text/Column/escape` and `Ui` folded into the new plugin. |
| Inputs | `GroupService.gearView()` (`GroupService.java:2722`) | Reads this player's last **shared** inventory and worn items (`roster.allCarried()`), the region (`here`), and `roster.searchSources()` (every member's bank, inventory, equipped, containers, rune pouch, quiver, seed vault, group storage). |
| Shopping hand-off | `GroupService.gearItem()` (`:2735`) | `itemManager.search` for an id, then Group Shopping v2 `request` or `addItems` through `GroupShopping.send`. Already a PluginMessage caller. |
| Region trigger | `GroupService.java:1407` | On entering a region with a rule, redraw. |
| Slayer task source | `EventChat.java` (patterns `NPC_ASSIGN*`, `SLAYER_GEM`, `NPC_CURRENT`, `SLAYER_CLEARED`), `SlayerWatch`, `EventWatchers.slayerDialog` | GIM already parses the assigned task for its activity feed. Bring This needs the task too, see section 5. |
| Slayer rules today | `GearChecks.RULES` ids `slayer-*` | Region list is empty, so they are **hand-picked only**. Nothing triggers them from a task. This is the gap the salve idea fills. |

### Extra pieces on the PR #144 branch (not on main)

| Piece | Notes |
|---|---|
| `GearBook.java` | The player's edits to the starting rules, their own custom rules (`MAX_CUSTOM` 30, `MAX_LINES` 40, `MAX_NAMES` 20), skip toggles, as JSON in **one hidden config key**: `KEY_GEAR_BOOK = "gearBook"` under GIM's group (`gimutilities`), default `""`. Never sent to the group. |
| `GearChecks` (785 lines) | Starting table plus any-of kinds, counts, optional lines, "Make shopping list". |
| `GearTab` (559 lines), `GearIcons` | The editor UI, icons. |
| Tests | `GearBookTest`, `GearChecksTest`. |

### Why this is not a pure copy of the Compare split

Compare only needs a one-way snapshot. Bring This **needs what teammates carry and bank**, and GIM holds that today
in `GroupRoster`. Three ways to supply it were weighed:

1. GIM sends a `snapshot` of group sources (Compare's shape). Teammates must run GIM, and GIM must be the group
   source forever. Bring This would be useless alone.
2. Bring This reads the roster through reflection. **Rejected**: reflection is an automatic Hub rejection.
3. **Bring This owns its own party sync** (Group Shopping's shape), sharing only what the rule table cares about.
   Works solo, works for a group where only some run GIM. **Recommended.**

## 2. Name and Hub compliance

**Recommendation: `Bring This`.** Slug and config group `bringthis`, repo `VinnyVanGogh/bring-this-plugin`, scaffolded
under `~/Documents/dev/runelite_plugins/` by `scripts/new-plugin.sh "Bring This"`. Package
`com.vinnyvangogh.bringthis`. Matches the feature name players already know from GIM.

Slug check, run 2026-12-01 against the live Hub index (`api.runelite.net/runelite-1.13.9/pluginhub`):

| Candidate | On the Hub? |
|---|---|
| `bring-this`, `bringthis`, `bring-check`, `bring-list`, `gear-check`, `gearcheck` | **No** (grep of the index returned nothing) |
| `packcheck` (8 installs), `slayer-prep-check` (54), `slayer-item-reminders` (34), `slayer-prep-assistant`, `visual-ready-check` (4) | Taken, similar purpose. Not a name conflict, but see "overlap" below. |

`new-plugin.sh` re-checks the slug at scaffold time and refuses a taken one, so this check is repeated by the tool.

**Overlap, to be honest about it.** Slayer reminder plugins and "pack check" plugins exist. Bring This is differentiated
by group awareness (who in your party holds the missing item, one click to request it through Group Shopping). Without
that it is a smaller copy of `slayer-item-reminders`. The Hub PR body must say this.

### Compliance verdicts (runelite-compliance method)

Rules read from `skills/runelite-compliance/references/forbidden-features.md`. Each feature needs the nearest rule and a
precedent; both go into the new plugin's `BRIEF.md` Phase 0.

| Feature, as information the player gets | Nearest rule | Why it is on the allowed side | Precedent | Verdict |
|---|---|---|---|---|
| "Your inventory or worn gear lacks X for this boss, raid or place" (the whole Bring This table) | Boss & Combat Restrictions: "No additional visual or audio indicators of a boss mechanic" and "No combat prayer recommendations" | It reports **your own carried items**, not a mechanic, a hazard, a timing or a prayer. It does not say how to fight. Antifire for Vorkath is gear prep, like the base client's item reminders. Keep every line an **item**, never a prayer or a style. | Base client Slayer and Item Charges plugins (own-state reminders); Hub `slayer-item-reminders` (items to bring per task), `slayer-prep-check` | allowed, with precedent |
| "Teammate Alex holds a Shark in their bank" | Data & Privacy: "No crowdsourcing data about other players" | Only **own group members who chose to share**, over RuneLite Party, as GIM already does. No other-player scraping, no HTTP exposure. | GIM's own sharing (shipped), Group Shopping (shipped), Hub `Homebase`-style looting-bag sync (per GIM research doc) | allowed, with precedent |
| Auto-select the rule when entering Vorkath, Zulrah, CoX, ToB, ToA and so on | Boss restrictions: "New high-end PvM boss plugins are not accepted" | This is not a boss plugin: no mechanic, no combat help. The rule is still near the blanket policy, so the table stays **item lists only** and the README says it is a checklist. Raid entry detection uses the region id already shipped in GIM. | GIM shipped it; `toa-gear-inspector` (24 installs) is on the Hub | allowed, no clean precedent for raids: expect to defend this in the PR |
| Undead-task salve amulet reminder (section 5) | Same boss rule: "additional visual or audio indicators of a boss mechanic" | A salve amulet is gear, undead status is public task information, and the reminder fires on a task **assignment or bank visit**, not mid-fight. No hazard, timing or attack is mentioned. | `slayer-item-reminders` (infobox after assignment, bank visit or task check) | allowed, with precedent |
| Request/add to shopping from a missing line | Menu Restrictions: "No new menu entries that send actions to the server" | Side-panel buttons talking to another plugin, no game menu change, nothing sent to the server. | GIM's shipped buttons | allowed, with precedent |

**Deliberately not built** (stops re-proposal): prayer or attack-style advice, "what to bring" lines that name a
mechanic (e.g. "bring Piety for Vorkath"), mid-fight reminders, any PvP-area rule (target scouting and level-based
indicators), reading other players' gear who are not in the party.

## 3. What moves out of GIM, what GIM keeps

### Moves to Bring This

| From GIM | To Bring This |
|---|---|
| `GearChecks.java`, `GearChecksTest.java` | `Rules` / `RuleCheck` (same logic, same table; engine ported, never rewritten, existing test vectors pass unchanged) |
| `GearTab.java` | The sidebar panel (its own `PluginPanel`, not a GIM tab) |
| Region-pick logic in `GroupService.java:1407` | Bring This's own `GameTick` / region reader |
| Request / add actions | Bring This calls Group Shopping directly (section 4) |
| README "Gear" bullet | Moves to Bring This README, replaced in GIM by one line pointing at it |

### GIM keeps (a caller only, like the Compare tab)

- The **Gear** tab stays so GIM "still feels native": with Bring This absent it shows one card, "Install Bring This
  to check what to bring (from the Plugin Hub)." With it present it shows one line (the current place's verdict from
  the last `status` event) and an **Open Bring This** button that sends `open`.
- RUNELITE-632's **Group page "Bring this" section** is the same thing: one read-only block fed by `status`, with an
  Open button and the install hint when Bring This is absent. It must not call `GearChecks`, otherwise GIM cannot
  delete the code. This is also the "as little code as possible" the Board asked for there.
- Roster, banks, party sync and everything members share (`GroupRoster`, `GroupCodec`, `searchSources`) are unchanged.
  Bring This does **not** read them.
- `SlayerWatch` and the Slayer activity feed events stay in GIM (they feed the Discord and event feed, not Bring This).
- GIM never deletes Bring This's old settings (section 7).

### Settings

- **On main there is no Gear state**: `GroupIronmanConfig` has no gear key (grep for "gear" finds none), the rules are
  static and the inputs live in the roster. Nothing to migrate.
- **On the PR #144 branch there is one**: hidden key `gearBook` (group `gimutilities`), the player's custom lists and
  edits. If #144 ships in GIM before this split, that key holds real user data and Bring This must import it
  (section 7). If #144's gear work is ported straight into Bring This instead, there is no GIM-side key to import.

## 4. Contract: `PluginMessage`, namespace `bring-this`, v1

Same transport rules as Group Shopping v2: no reflection, no shared classes, bus posts on the poster's thread, the
receiver hops to the client or Swing thread. Envelope on every message: `v` (1), `source` (`"bring-this"` or
`"gim-utilities"`), optional `ref` (at most 64 chars, echoed). A receiver ignores its own `source` and unknown `v`.
Numbers may arrive as any `Number`. Fixtures in `src/test/resources/contracts/bring-this-v1/`, run in both repos by
a contract test (copy byte for byte, like Compare).

### In (caller to Bring This)

| Name | Data | Effect |
|---|---|---|
| `hello` | envelope, `version` | Answered with `started`. |
| `open` | envelope, optional `rule` (a rule id, e.g. `"vorkath"`) | Opens the side panel, optionally on a rule. |
| `check` | envelope, `rule` | Answered with `status` for that rule without opening anything. |

### Out (Bring This to everyone)

| Name | Data | When |
|---|---|---|
| `started` | `version` | Start, and answering `hello`. |
| `stopping` | envelope | Shutdown. |
| `status` | `rule`, `title`, `problems` (int), `missing` (list of labels), `equip` (list), `placeBased` (bool), `ref` | When the active rule or its result changes, and answering `check`. GIM uses `problems` for its one line. |
| `slayerReminder` | `task`, `kind` (`"undead"`), `item` (`"Salve amulet"`), `have` (`"worn"`, `"carried"`, `"missing"`) | A new Slayer task triggered the reminder (section 5). Lets GIM or Discord relay mention it if the Board wants that. Optional, off by default in GIM. |
| `refused` | `request`, `reason`, `ref` | `bad-request` (unknown `rule`), `logged-out`. |

### Bring This to Group Shopping (caller of the existing v2 contract)

Unchanged from what GIM does today, moved: `request` (`items`, `name`) for "Request from group" and `addItems` for
"Add to shopping" (list name `Gear`, i.e. GIM's `GroupShopping.GEAR_LIST`), `solo: true` by default, answered with
`requestMade` / `listChanged` / `refused`. If `started` from `group-shopping` has not been seen, the line shows
Group Shopping's install hint. Item ids come from `ItemManager.search` on the client thread, as `gearItem` does now.

The three messages above need a Shopping-side check at build time: confirm GIM's `GroupShopping.java` builders are the
exact shapes `group-shopping-v2.md` documents (read, not assumed).

## 5. The undead-task salve amulet reminder

### What it does

When the player gets a Slayer task whose monster is undead, show **one prominent, dismissible reminder** to wear a
Salve amulet. "Big" means an infobox / overlay banner and a chat line, not a modal. Triggers: a new assignment, a bank
visit while the task is active, and an explicit "check task" button in the panel. Never mid-fight, never repeating
more than once a minute (same restraint as `slayer-item-reminders`).

States: **worn** (nothing shown, or a small green tick in the panel), **carried but not worn** ("Wear your Salve
amulet(ei)"), **missing and a teammate has one** ("Alex holds a Salve amulet(e) (bank)": same holders text as today),
**missing and nobody does** (offer Add to shopping).

### Inputs

- Task and monster: parse the assignment chat/dialogue, **reusing GIM's `EventChat` patterns** (`NPC_ASSIGN`,
  `NPC_ASSIGN_BOSS`, `NPC_ASSIGN_FIRST`, `NPC_CURRENT`, `SLAYER_GEM`, `SLAYER_CLEARED`). They are ported into Bring This
  with fixtures so it works without GIM. GIM keeps its own copy for the event feed. A duplicate of ~40 lines of regex
  is cheaper than a dependency; a follow-up could move the shared patterns to a tiny shared test fixture set.
- Undead flag: a **bundled static table** of task names to "undead" (resource `undead-tasks.txt`). Seeded from the OSRS
  Wiki's Salve amulet page and Slayer task pages at build time. **Unverified** list contents: known cases to check are
  Aberrant spectres (not undead), Banshees (no), Crawling hands (no, undead status is wiki-defined), Ghosts, Skeletons,
  Zombies, Shades, Revenants, Vorkath and Barrows brothers (wiki says whether salve applies). The table is data, not
  code, so a wrong row is a one-line fix.
- Gear: same worn/inventory/teammate logic as `GearChecks`, with a new `Salve` requirement whose names are
  `Salve amulet(ei)`, `Salve amulet(e)`, `Salve amulet(i)`, `Salve amulet`, matched through the existing dose-safe
  `matches`. Note the existing `revs` rule already has a Salve line, so one shared `Req` constant is reused.
- Interaction with Slayer helmet: the Salve overrides the helmet's accuracy bonus against undead (wiki fact, **unverified**
  here). The reminder text should say "instead of your slayer helmet" only after that is confirmed on the wiki.

### Compliance (see section 2)

Own gear and own task only, shown at assignment/bank time. It states which **item** to wear, not how to fight. Closest
rule is "additional indicators of a boss mechanic"; it is not one because a monster being undead is public task
information, not a mechanic or hazard, and the reminder says nothing about timing, attacks or hazards. Precedent:
Hub `slayer-item-reminders` infoboxes. The PR body quotes that and the base client Slayer plugin.

### Config (frozen at first publish, so decided now)

| keyName | Type | Default |
|---|---|---|
| `salveReminder` | boolean | `true` |
| `salveBanner` | boolean (big banner overlay; off = chat line only) | `true` |
| `reminderCooldownSeconds` | int | `60` |
| `autoPickByRegion` | boolean | `true` |
| `autoPickByTask` | boolean | `true` |
| `shareWithParty` | boolean | `true` |
| `shareBank` | boolean (section 6) | `false` |
| `shareLists` | boolean (custom lists, section 6) | `false` |
| `shopAlert` | boolean (chat line when a teammate requests an item) | **to be decided with Group Shopping's `shoppingShopAlert`, section 8** |

Config group `bringthis`. Do not rename any key after the first release.

## 6. Storage, solo use, and its own party sync

### Storage

The starting rules are bundled. Persisted state, under config group `bringthis`, per RuneScape profile, written on
change and on logout: the player's **gear book** (edits to starting rules, custom rules, skips: the `GearBook` JSON
from PR #144, same caps `MAX_CUSTOM` 30 / `MAX_LINES` 40 / `MAX_NAMES` 20, same tolerant parse), the last picked
rule, and a "reminder shown for this task" marker (so a reload does not re-banner the same task). Files, if any, go through the **Filepath API** only
(lesson 1 in `LESSONS.md`), resources through `getResourceAsStream` only (lesson 2).

### Solo use

Fully works alone: it reads the player's own inventory, equipment and the **bank when it is open** (`ItemContainer` of
the bank on `ItemContainerChanged`), remembers the last bank snapshot **filtered to matching names only**, and answers
"you have it in the bank" for a missing worn/carried line. There is no group, no request button. "Nobody has it" becomes
"Not in your bank either" with Add to shopping if Group Shopping is installed.

### Party sync (its own, like Group Shopping)

- One RuneLite Party message class `VvgBringThisMessage` (class name is the wire id: never rename), payload JSON
  string `{"v":1,"k":"held","who":..., "inv":[...], "worn":[...], "bank":[...]}`.
- **Share the minimum**: only item **names that appear in the rule table** and their counts, per place (`inv`, `worn`,
  `bank`), not whole inventories or banks. Smaller and more private than GIM's roster, and enough for every
  `holders` line. A member's `bank` is shared only if the player turned on `shareBank` (default **off**) in this
  plugin, a stricter default than GIM's group sharing.
- Never joins or leaves a party (Plugin Hub rule, no auto-join). Re-sends on `UserSync` and party change, at most
  once per tick, only on change.
- A teammate without Bring This is simply not listed: the panel says "2 of 4 party members share with Bring This".
  It does **not** fall back to GIM's roster (no reflection, no dependency).
- Solo or no party: nothing is sent.
- **Shared custom lists (RUNELITE-553, moved here):** a second message kind `{"k":"lists",...}`, off by default
  (`shareLists`), sends the player's custom rules only (never edits to starting rules). Received lists are read-only,
  show the sharer's name and a "Copy to my lists" button, respect the same caps, and decode through the tolerant
  parser (bad input is dropped, never thrown).

## 7. Migration and one-time import

**Decision first: what happens to PR #144 (RUNELITE-516)?** Recommended: **do not merge #144 into GIM.** Port its
gear files (`GearBook`, `GearChecks`, `GearTab`, `GearIcons` and their tests, from commit `9222593`; only those files,
the PR also carries unrelated group-box work) into Bring This, and close #144 as superseded. Then GIM never ships a
`gearBook` key, there is **no data import**, and GIM's size drops by the whole gear feature (R05 relief is only
~8.6k tokens by #144's own measurement, so the split does not clear R05 alone: RUNELITE-362's other cuts are still
needed). If the Board instead wants #144 merged first (users get the editor sooner), then:

- Bring This, on first start per profile, reads GIM's `gearBook` **read-only** via
  `ConfigManager.getConfiguration("gimutilities", "gearBook")`, parses it with the same tolerant parser, writes it to
  its own `bringthis` key if that key is unset, and never writes or deletes GIM's (Compare's approach). Nothing is
  said in game. An empty or unreadable value is the starting table.

On main today there is nothing to import. What migrates is the user and the feature:

1. **Release order: Bring This first, then GIM.** Same lesson as Compare ("until it ships, a GIM user sees only the
   install card"): the GIM release that removes `GearChecks` and `GearTab` must not go out before Bring This is live
   on the Hub. Both PRs are opened together; the GIM one is held.
2. GIM release N: the Gear tab keeps working (current code) and gains the `hello` handshake and the install/open
   card **alongside**. Release N+1: delete `GearChecks.java`, `GearTab.java`, `GearChecksTest.java` and the
   `gearView`, `gearItem`, region-pick code, in the same PR as the GIM `bring-this` contract test. Two releases, so a
   user who has not installed Bring This yet is not surprised.
3. Bring This first start, no import message needed. It shows nothing in game (same as Shopping's silent import).
4. A user who relied on the Slayer rules being hand-picked (they had no trigger) gets them auto-picked now, a
   behaviour change to call out in the release notes.
5. Old GIM clients: no `bring-this` messages are sent, nothing breaks.

If the Board wants a GIM roster fallback for teammates who have GIM but not Bring This, the migration adds an optional
`snapshot` message (Compare style) in a v2. Not in v1, see section 8.

## 8. Decisions for the Board (each with a recommended answer)

| # | Decision | Recommendation | Why |
|---|---|---|---|
| 1 | Name | **Bring This** | Free on the Hub, matches the feature. |
| 2 | Source of teammate items | **Own party sync, rule-table items only** | Works solo and with mixed installs; no reflection; least data. |
| 3 | GIM roster fallback for non-Bring-This teammates | **No in v1** | It would make Bring This depend on GIM; add as v2 if asked. |
| 4 | Share banks | **Off by default** | Banks are the sensitive part and GIM already offers full sharing. |
| 5 | Salve reminder style | Banner + chat line, once per minute, only at assignment/bank/check | Matches precedent, avoids nagging. |
| 6 | Undead table source | Bundled from the Wiki, reviewed by the Board before build | Keeps it data, avoids a runtime wiki call (a third-party network call would need `warning=` on the manifest). |
| 7 | Release order | Bring This first, GIM removal one release later | Avoids the empty-install-card window. |
| 8 | GIM Gear tab and RUNELITE-632 Group-page section | Install card / one line from `status` + Open button | Same as Compare, keeps GIM feeling native, keeps the code deletable. |
| 9 | PR #144 (editable lists) | Port its gear files into Bring This, close #144 as superseded | Avoids shipping a `gearBook` key from GIM and importing it later; the other option is in section 7. |
| 10 | RUNELITE-553 (share custom lists) | Move into Bring This, off by default | Same opt-in idea, built on the new party sync. |

None of these are blocking to start writing; the build starts once the Board has read this.

## 9. Risks and threat model

| Risk | Handling |
|---|---|
| Hub reviewer reads it as boss assistance | Item lists only; every rule is an item; PR body cites precedent; "deliberately not built" list in `BRIEF.md`. |
| Players overshare banks | `shareBank` off by default; only rule-table names leave the machine. |
| A wrong undead row nags or misses | Static data file, tested, one-line fix; reminder is dismissible. |
| Regex drift vs GIM | Fixture tests on both sides; the same chat lines in both. |
| Reflection or classloader slip | `HubRulesTest` and `scripts/preflight.sh` fail the build (template). |
| Config key freeze | Table in section 5 is final before first publish; renaming resets users. |
| Group Shopping contract drift | Bring This's contract test replays Group Shopping's v2 fixtures. |
| Performance | Region/inventory checks per tick must stay under the 1 ms avg / 5 ms max budget: `PerfProbe` on the rule check and the bank filter, `BringThisPerfTest`, `runLowEnd` / `perfReport` clean. |
| Cannot verify in game | The hand-off gives the user a checklist (section 10, last task); no input automation. |

## 10. Test plan (failures first)

1. Contract fixtures, malformed first: wrong `v`, own `source`, missing `rule`, unreadable item maps, `ref` over 64 chars.
2. `GearChecks` vectors ported unchanged and passing.
3. Chat regex fixtures for every Slayer assignment line, including cancel and "still hunting".
4. Salve states: worn, carried, missing with a teammate, missing with nobody; non-undead task shows nothing.
5. Cooldown and "shown for this task" marker: reload mid-task does not re-banner.
6. Party: member leaves, joins, has no Bring This; bank off means no bank entries in the payload.
7. Hub rules: `HubRulesTest`, `scripts/preflight.sh --build`.
8. Perf tests and `runLowEnd`.
9. In-game check by the Board (not automated): enter Vorkath's region, take an undead task from a Slayer master,
   open the bank with and without a Salve amulet.

## 11. Task list for the build (after Board review)

Each is a StayPoint task in the RuneLite organization. Items 2 to 4 can run in parallel after 1.

1. **Scaffold** `Bring This` with `scripts/new-plugin.sh "Bring This" --with overlay,stats` (check the module list
   first); fill `BRIEF.md` Phase 0 with section 2's table; add `AGENTS.md` ignore per lesson 13.
2. **Port the engine**: `GearChecks` and its test vectors, `GearTab` panel, region pick; **from PR #144's head
   `9222593` (gear files only)** if the Board agrees to decision 9, else from main. Zero logic changes. Note: the
   ported code is large (`GearChecks` 785 lines, `GearTab` 559, `GearBook`), so check `tools/tokens.py` on the new
   plugin stays well under the 200k Hub limit (it will: this is a small plugin).
3. **Own party sync**: `VvgBringThisMessage`, codec, rule-table filter, `shareBank`, shared custom lists (553), tests.
4. **Contract**: `docs/contracts/bring-this-v1.md` (from section 4), fixtures, the Group Shopping v2 caller.
5. **Salve reminder**: task parse port, `undead-tasks.txt` (Board review), banner, config, tests.
6. **Perf kit** (`scripts/add-perf.sh`, already in the scaffold) and `PerfProbe` on the hot paths.
7. **GIM release N**: `hello`, install/open card next to the existing Gear tab, contract test copy. Coordinate with
   RUNELITE-632 (Group page) so it consumes `status`, not `GearChecks`.
8. **README, SETUP, screenshots, `tools/hub_ready.py`**, then `runelite-hub-submit` (manifest, PR body with the
   `slayer-item-reminders` precedent and the overlap note, watcher).
9. **GIM release N+1**: delete the ported files and wiring; release notes mention the new plugin. Close RUNELITE-516
   / PR #144 (superseded), RUNELITE-553 (moved) and RUNELITE-180 (done), with links.
10. **Template lessons**: record anything a review comment teaches (see below).

Template lessons: none yet (this is a plan, no review comment or compliance fix has happened). Rows to add when the
build runs: the "second split from GIM" pattern (own party sync vs snapshot) and the undead-table review.
