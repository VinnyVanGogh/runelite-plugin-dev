# Bank Interface Overlap Plan (owned plugins)

**Task:** `task-54d81382` (`RUNELITE-626`) · **Date:** 2026-12-01 · **Status:** plan only, no code

The Board, 2026-11-30: *"all of these plugins seem to overlap each other in this bank thing. We gotta either fix that or just make them in the sidebar, and maybe open something in the panel when they open the bank that they can close, or turn off what opens by default in the overlay."*

**Builds on:** [`docs/overlay-audit.md`](overlay-audit.md) (2026-11-21), which already flagged the missing title-bar collision check in Bank Views (§2.4) and Return Sets (§2.6, `BankGearButtons`). This plan measures the collisions and picks one rule.

---

## 0. Sources and method

Every citation is `origin/main` of the plugin repo under `~/Documents/dev/runelite_plugins/10-plugins-owned/`, read on 2026-12-01:

| Plugin | Repo | `origin/main` |
| --- | --- | --- |
| Quest Route | `questpath-plugin` | `ca0d627` |
| Return Sets | `return-sets-plugin` | `963b463` |
| Bank Views | `bank-views-plugin` | `d9d250f` |
| Combat & Skilling Vitals | `combat-vitals-plugin` | `439a0db` |
| GIM Utilities | `group-ironman-plugin` | `5188793` |
| Group Shopping | `group-shopping-plugin` | `3cf123f` |
| Skill Boosts, Build Guard, Discord Relay, Player Compare | own repos | searched; no bank widgets |

RuneLite core facts come from `~/Documents/dev/runelite_plugins/runelite-core` at `41f2c28` (2026-11-11).

**How the search was done:** `git grep` for `Bankmain|SharedBank|BANKMAIN|Bankside|createChild|WidgetItemOverlay` in each repo's `src/main`, then I read every hit. Paths below are relative to each plugin's `src/main/java/com/vinnyvangogh/<pkg>/`.

---

## 1. Inventory: every owned surface on or over the bank

### 1.1 Bank title-bar buttons (widgets on `InterfaceID.Bankmain.UNIVERSE`, row `y = 5`, `25 × 25`)

| # | Plugin · surface | `file:line` | x range | Shown when | Attached on |
| --- | --- | --- | --- | --- | --- |
| T1 | Return Sets: **Filter** (search icon, 5 ops) | `BankGearButtons.java:178-191` | **305-330** | `bankButton` (default **on**, `ReturnSetsConfig.java:86-96`) | every `GameTick` (`ReturnSetsPlugin.java:239-242`) |
| T2 | Return Sets: **Lock inventory** (backpack) | `BankGearButtons.java:222-239` | **330-355** | **always** while the bank is open. No config. | every `GameTick` |
| T3 | Return Sets: **Lock gear** (equipment) | `BankGearButtons.java:241-264` | **355-380** | only while the bank's worn-items view (`Bankmain.WORNITEMS_CONTAINER`) is open | every `GameTick` |
| T4 | Bank Views: **view toggle** (item icon of the active view) | `BankViewsPlugin.java:109-112`, `:1654-1696` | **371-396** | any view enabled (`valueTiersEnabled` default **on**, `BankViewsConfig.java:34-44`) | `WidgetLoaded BANKMAIN` (`BankViewsPlugin.java:502-508`) |
| T5 | Quest Route: **View tab / Hide tab** (backpack sprite 777) | `BankButton.java:37-62`, `:115-141` | prefers **380-405**, steps left with `BankButtonSlots.pick` (`BankButtonSlots.java:37-51`, gap 3, min x 250) | `bankButton` (default **on**, `QuestpathConfig.java:1051-1062`) | `WidgetLoaded BANKMAIN` (`QuestpathPlugin.java:3982-3991`) |
| ext | Quest Helper (third party, not owned) | quoted in `BankButton.java:46-51` | 408-433 | (not verified in Quest Helper's own source) | n/a |

Bank Views also hangs the same toggle on `SharedBank.UNIVERSE` (group storage) at the same x (`BankViewsPlugin.java:1668-1670`). No other owned plugin draws there.

### 1.2 Bank grid rearrangers (they move the bank's own item widgets)

| # | Plugin · surface | `file:line` | What it does | Shown when |
| --- | --- | --- | --- | --- |
| G1 | Bank Views: `GroupedBankRenderer` | `GroupedBankRenderer.java:129-140, 244-298`; hook `BankViewsPlugin.java:644-690` | regroups `Bankmain.ITEMS` under section headers, 8 per row, start x 51 | a view is active; it stands down while a tag tab or a non-zero bank tab is open (`:648`, `:680`) |
| G2 | Quest Route: `BankTabLayout` | `BankTabLayout.java:47-60`, gate `:221` | rebuilds `Bankmain.ITEMS` as Quest Route's needs list, 8 per row, start x 51 | `bankTab` (default **on**, `QuestpathConfig.java:1036-1049`) **and** the title button is lit |
| G3 | Return Sets: bank filter | `BankGearButtons.java:375-400` (+ `filterTagOpener`) | opens a Bank Tags tag tab, `Return Sets` or `Return Sets (Missing)` | Filter button clicked |

### 1.3 Overlays drawn over the bank

| # | Plugin · surface | `file:line` | Anchor · layer | Size | Shown when |
| --- | --- | --- | --- | --- | --- |
| O1 | Return Sets: `BankItemOverlay` | `BankItemOverlay.java:61-105` | `DYNAMIC` · `ABOVE_WIDGETS` | per slot: cyan outline and quantity badge on bank items, plus 28 ghost slots on `Bankside.ITEMS` | `bankOverlay` (default **on**, `ReturnSetsConfig.java:74-84`) and an active set. **Not gated on the Filter button.** |
| O2 | Quest Route: `BankNeedsOverlay` | `BankNeedsOverlay.java:38`, gate `:93` | `WidgetItemOverlay` on bank slots | per slot: outline and an outstanding count above the slot | `bankHighlight` (default **on**) and the title button is lit |
| O3 | Quest Route: `BankListOverlay` ("Needed from your bank") | `BankListOverlay.java:30-103`; anchor in `QuestpathOverlay.java:61-62` | `TOP_LEFT` · `ABOVE_SCENE` | Quest Route overlay width (`overlayItemsWidth`), up to 12 rows per band | `bankList` (default **on**, `QuestpathConfig.java:1064-1075`), the bank is open, and the title button is lit |
| O4 | Return Sets: `ReturnSetsOverlay` (HUD card) | `ReturnSetsOverlay.java:39-82` | `TOP_LEFT` · **`ABOVE_WIDGETS`** | resizable; at least `ComponentConstants.STANDARD_WIDTH` | whenever enabled and a set is active. **Not hidden while the bank is open.** |

### 1.4 Checked and not a bank overlap

| Plugin | Finding | `file:line` |
| --- | --- | --- |
| Combat & Skilling Vitals | The side pillars sit beside the bank-side inventory, using the same offsets as core Status Bars, so they never cover the bank. Its `TOP_LEFT` cards use the default layer (`UNDER_WIDGETS`, `Overlay.java:77` in core), so the bank draws on top of them. | `SidePillars.java:47-52`; `PillarOverlay.java:69-70` |
| GIM Utilities | Reads bank and storage contents only. `GroupBoxOverlay` is `TOP_LEFT` on the default layer. | `GroupService.java:1080, 1376-1381`; `GroupBoxOverlay.java:41` |
| Group Shopping | Re-checks its lists when the bank opens; draws nothing there. | `GroupShoppingPlugin.java:415-424` |
| Skill Boosts, Build Guard, Discord Relay, Player Compare | No bank widget references in `src/main`. | `git grep` returned nothing |

---

## 2. Overlap map

The bank's title-row x offsets are absolute inside a fixed-width bank frame (`BankButton.java:39-45`). **Collisions C1-C5 therefore happen at every window size, in fixed and resizable mode alike.** Only C6 depends on window size.

| # | What collides | Overlap | When | Root cause |
| --- | --- | --- | --- | --- |
| **C1** | Bank Views toggle T4 (371-396) over Return Sets Lock gear T3 (355-380) | **9 px** | every time the worn-items view is open, both plugins on | both use fixed x; neither checks the row |
| **C2** | Quest Route T5 against Bank Views T4 | **16 px** (QR at 380, BV at 371) | when Quest Route's `WidgetLoaded` handler runs before Bank Views'. The order between plugins is not defined. | `BankButtonSlots.pick` can only avoid widgets that already exist, and Bank Views never checks |
| **C3** | Quest Route T5, after stepping left to **343-368**, against Return Sets T2 (330-355) and T3 (355-380) | **12 px** with Lock inventory, **13 px** with Lock gear | whenever Bank Views attached first (QR steps to `371 - 3 - 25 = 343`). Return Sets attaches on the **next game tick**, so Quest Route never sees it, and Return Sets never checks. | attach timing (`WidgetLoaded` vs `GameTick`) and fixed x |
| **C4** | Two grid rearrangers, G1 (Bank Views) and G2 (Quest Route), plus G3's tag tab | whole item grid | Bank Views view active and the Quest Route tab lit in the same session; whichever rebuild runs last wins | no shared owner of `Bankmain.ITEMS`. Bank Views yields to tag tabs; whether Quest Route does is **unverified** |
| **C5** | Two slot markers, O1 (Return Sets cyan outline and badge) and O2 (Quest Route outline and count), on the **same slot** | per slot: two outlines, two count badges | an item is in both the active return set and the quest plan, and the QR button is lit. O1 is on even when nobody pressed anything. | O1 is not gated on its own bank mode |
| **C6** | Return Sets HUD card O4 (`ABOVE_WIDGETS`) **over the bank's left side**. Quest Route's list O3 (`ABOVE_SCENE`) **hidden under the bank** | card-sized | **Fixed mode: always.** Resizable: when the game viewport is narrower than about `488 + 2 × (card width + ~10)`, roughly **< 950 px** for a 220 px card (an estimate, to confirm in game) | O4 never hides for the bank. O3 is meant to sit "beside the bank" but uses a corner snap under the widget layer, and the `TOP_LEFT` stack also holds GIM, Vitals, Group Shopping and Return Sets cards |

Title-row picture with both plugins on and the worn-items view open (Bank Views attached first):

```
x:  305      330      355      380      405  408      433
    [RS Filt][RS Inv ][RS Gear]                [Q.Helper]
                           [BV toggle]               (371-396)  <- C1
                [QR stepped]                         (343-368)  <- C3
```

---

## 3. One layout rule for every owned plugin

### Options compared

| Option | Fixes C1-C3 (title row) | Fixes C4-C6 | Hub risk | Cost | Verdict |
| --- | --- | --- | --- | --- | --- |
| **(a) Sidebar-first.** Bank controls live in each plugin's panel. The panel can auto-open on bank open, behind a config. | only if title buttons are also cut down; on its own it leaves buttons in place | yes: lists and HUD cards leave the bank | low. Panels are the standard surface | medium, per plugin | **chosen, with the slot table below** |
| (b) One shared bank dock strip with fixed slots | yes | no (grid, markers and HUD untouched) | medium. A strip of custom widgets is more interface for review to question, and someone has to own the strip (`PluginMessage` handshake, ordering, a gap when a plugin is uninstalled) | high | no |
| (c) Bank overlays off by default | no. A user who turns them on collides again | partly | low | low | no. It hides features instead of fixing the layout |

### The rule: "Sidebar-first, one reserved button"

1. **One title-bar button per plugin, at most, at a reserved x.** The button only toggles that plugin's bank mode or opens its panel. Every other action moves into the panel or into that button's own right-click ops. Reserved slots, right to left, `25 px` wide with `3 px` gaps:

   | Slot x | Owner |
   | --- | --- |
   | 408 | left for Quest Helper (third party) |
   | **380** | Quest Route |
   | **352** | Bank Views |
   | **324** | Return Sets |
   | 296 and below | free for a future owned plugin. Title text starts at about 250 (`BankButton.java:56-61`) |

   Fixed slots make attach order irrelevant: nobody has to see anyone else first, so the C2/C3 race disappears. `BankButtonSlots.pick` stays only as a fallback against **third-party** widgets.
2. **No owned HUD card draws over the open bank.** An overlay that must appear while the bank is open either attaches to a bank widget (`DYNAMIC`, positioned from the widget's bounds) or moves to the panel. Corner-snapped `ABOVE_WIDGETS` cards hide while `Bankmain.UNIVERSE` is visible. This fixes C6.
3. **Bank lists belong in the sidebar.** "What to withdraw" lists (Quest Route O3, the Return Sets readiness card) show in the plugin's panel. A new per-plugin `Open panel when the bank opens` config, **default off**, opens it with `ClientToolbar.openPanel`. The user closes the panel normally. Default off is what the Board asked for ("turn off what opens by default"), and it stops two plugins fighting over the one sidebar.
4. **One owner of the item grid at a time.** A plugin that rearranges or filters `Bankmain.ITEMS` (G1, G2, G3) broadcasts `PluginMessage("vvg-bank", "grid", {"owner": <plugin>})` when it takes the grid. The others leave their mode, unlight their button, and restore the grid. This uses the sanctioned cross-plugin channel (`LESSONS.md` row 5), never reflection. Fixes C4.
5. **Slot markers only while their plugin's bank mode is lit.** Return Sets O1 follows its Filter state, as Quest Route O2 already does (`BankNeedsOverlay.java:93`). When both are lit, the item-grid owner from rule 4 is the one that marks slots. Fixes C5.

### Hub compliance notes

- **No menu clutter.** The rule *removes* two Return Sets buttons, and adds no `MenuEntry` to items, NPCs or objects. Ops on a plugin's own title-bar widget only appear while the cursor is over that widget. The same pattern is used by Quest Helper's bank button and core Bank Tags' widgets (precedent quoted in `BankButton.java:46-51`; Quest Helper source not re-read here).
- **Auto-open panel** uses the public `ClientToolbar.openPanel(NavigationButton)`, defaults off, and fires once per bank open, never in a loop. Quest Helper has an auto-open-sidebar setting **(precedent unverified; check in its config before shipping)**.
- **Cross-plugin coordination only via `PluginMessage`** (`net.runelite.client.events.PluginMessage`, payload `Map<String, Object>`). No reflection.
- **Pre-existing risk this plan does not fix.** `template/modules/BACKLOG.md:87-93` records that moving bank item widgets and re-applying `Withdraw-*` with `setAction` (Quest Route `BankTabLayout`, and the same technique in Bank Views `GroupedBankRenderer`) touches two Hub rules: *no menu entries that send actions to the server* and *no moving click zones*. Rule 4 reduces the conflict but does not settle compliance. That gets its own follow-up (task 12 below).
- **Config keys freeze.** The new keys are additions. No existing `keyName` is renamed. Quest Route's `bankList` default flips to off (O3 moves to the panel), and its key stays as it is.

---

## 4. Per-plugin changes (task titles)

Each title below becomes one StayPoint task in the **RuneLite** organization, against the plugin's repo. Order: **task 1 first**, because the rest vendor what it adds.

| # | Repo | Task title | Fixes |
| --- | --- | --- | --- |
| 1 | `runelite-plugin-dev` | Template: add `template/modules/bank/` with the reserved title-bar slot table (`BankTitleSlots`), the `vvg-bank` grid-owner `PluginMessage` contract, a hide-over-bank overlay helper, and a `HubRulesTest` check that no corner-snapped `ABOVE_WIDGETS` overlay renders while `Bankmain` is open | all (shared kit) + `LESSONS.md` row |
| 2 | `return-sets-plugin` | Return Sets: collapse the three bank title-bar buttons into one Filter button at reserved x 324; move Lock inventory and Lock gear into the panel (and the Filter button's ops) | C1, C3 |
| 3 | `return-sets-plugin` | Return Sets: hide `ReturnSetsOverlay` while the bank is open and show the readiness card in the panel; add `Open panel when the bank opens` (default off) | C6 |
| 4 | `return-sets-plugin` | Return Sets: gate `BankItemOverlay` slot highlights on the Filter mode, and join the `vvg-bank` grid-owner handshake when the filter opens a tag tab | C4, C5 |
| 5 | `bank-views-plugin` | Bank Views: move the view toggle to reserved x 352 on Bank and Group Storage | C1, C2 |
| 6 | `bank-views-plugin` | Bank Views: join the `vvg-bank` grid-owner handshake (leave the grouped view when another owner takes the grid); add `Open panel when the bank opens` (default off) | C4 |
| 7 | `questpath-plugin` | Quest Route: pin the bank button to reserved x 380, keeping `BankButtonSlots.pick` only as a fallback for third-party widgets | C2, C3 |
| 8 | `questpath-plugin` | Quest Route: move "Needed from your bank" (`BankListOverlay`) into the panel's Items tab, flip the `bankList` default to off, and add `Open panel when the bank opens` (default off) | C6 |
| 9 | `questpath-plugin` | Quest Route: join the `vvg-bank` grid-owner handshake for `BankTabLayout` and confirm it yields to an open tag tab | C4 |
| 10 | GIM, Group Shopping, Combat & Skilling Vitals, Skill Boosts, Build Guard, Discord Relay, Player Compare | **No task.** No bank surfaces (§1.4) | n/a |
| 11 | each touched plugin | In-game check per PR (the Board's eyes; no automated input): bank open in fixed mode, resizable at 800 px and 1280 px, worn-items view on and off, with all three plugins plus Quest Helper installed. Every button visible, none overlapping | verification |
| 12 | `runelite-plugin-dev` (follow-up) | Compliance review: bank grid relocation with `setAction` in Bank Views `GroupedBankRenderer` and Quest Route `BankTabLayout` against the Hub rules in `BACKLOG.md:87-93` | pre-existing risk |

---

## 5. Assumptions and how each was checked

| Assumption | Check | Status |
| --- | --- | --- |
| Overlays without `setLayer` draw under the bank | core `Overlay.java:77`: `layer = OverlayLayer.UNDER_WIDGETS` | verified |
| Bank title-row offsets do not change with window size | `BankButton.java:39-45` (absolute x in a fixed-width frame); all three plugins use absolute `setOriginalX` | verified in code. In game: task 11 |
| Order between plugins' `WidgetLoaded` handlers is undefined | the EventBus dispatches to subscribers in registration order, which depends on plugin load order. Not checked in core here | **unverified** |
| Quest Helper sits at x 408 | comment in `BankButton.java:46-51` | **unverified** against Quest Helper source |
| The C6 resizable threshold is about 950 px | arithmetic from a bank width of about 488 and a 220 px card | **estimate**, to confirm in game |
| Quest Route `BankTabLayout` yields to an open tag tab | not read past `:221` | **unverified**, covered by task 9 |

## 6. Risks

- **Grid-owner handshake loops.** Two plugins could hand the grid back and forth. Mitigation: a receiver only *leaves* its mode and never re-broadcasts on receipt. The test plan starts with the A→B→A case.
- **Moving Return Sets' Lock buttons into the panel** costs one click for people who use them in the bank. Their ops stay on the single Filter button, so a right-click reaches them.
- **Default flips** (`bankList` → off) change behaviour for existing users. Each plugin's `WhatsNew`/`UpdateNotes` line says where the list went.

## 7. Test plan (failure cases first)

1. Bank Views loaded first, then Quest Route, then Return Sets, with the worn-items view open. Assert no two owned buttons' `[x, x+25)` ranges intersect (pure test over the slot table and widget scan).
2. Same with the reverse load order.
3. A third-party widget sits at 380. Quest Route falls back to `BankButtonSlots.pick` and lands clear of both the widget and the reserved slots.
4. Grid handshake: Bank Views takes the grid, then Quest Route, then Bank Views. Assert exactly one owner and no message storm (count broadcasts ≤ 3).
5. `ReturnSetsOverlay.render` returns `null` while `Bankmain.UNIVERSE` is visible (headless test with a stub client).
6. `BankItemOverlay` draws nothing while the Filter mode is `OFF`.
7. Positive path: each plugin alone still shows its button and panel content.
8. Manual, task 11: screenshots in fixed mode and in resizable at 800 px and 1280 px.

Template lessons: follow-up task-9e35b2fe (RUNELITE-629): task 1 above, the `bank` module and its `LESSONS.md` row
