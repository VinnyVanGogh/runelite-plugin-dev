# 7-Plugin Overlay & Sidebar Panel Audit + Ready-to-Run Fix Briefs

**Standard Reference:** [docs/overlay-standard.md](overlay-standard.md)  
**Audit Date:** 2026-11-21  
**Scope:** Every `Overlay`, `OverlayPanel`, `WidgetItemOverlay`, in-interface `Widget` helper, `PluginPanel`, and sidebar tab/page class across all 7 owned plugins under `~/Documents/dev/runelite_plugins/10-plugins-owned/`.

---

## 1. Audited Repositories & Summary Scorecard

> **Checkout Note (`group-ironman-plugin`):** The root checkout at `~/Documents/dev/runelite_plugins/10-plugins-owned/group-ironman-plugin` sits on an older local branch; `group-ironman-plugin/.worktrees/final-main` tracks `origin/main` (`d82619a`, maintained by `scripts/dev-loader.sh`). All GIM file/line citations below reference `origin/main` (`d82619a`). All other 6 repositories have local `main == origin/main`.

| # | Plugin (`displayName`) | Repo Directory | Audited `origin/main` SHA | Surfaces Audited | Compliant (`Yes`) | `Partial` | Non-Compliant (`No`) | Related In-Flight StayPoint Tasks |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | **GIM Utilities** | `group-ironman-plugin` | `d82619a` | 14 | 3 | 6 | 5 | `task-8f9e4bca` (Compare tab), `task-a111c0f7` (Group box empty cutoff), `task-5fdfa0fc` (Map marker colours) |
| 2 | **Combat & Skilling Vitals** | `combat-vitals-plugin` | `d0672b4` | 16 | 7 | 4 | 5 | `task-56a45b72` (Target panel), `task-f80193c7` (Splash + Clean/Retro skilling card), `task-3340bbc9` (PR #78 LiveSection) |
| 3 | **Quest Route** | `questpath-plugin` | `0740a03` | 25 | 2 | 8 | 15 | — |
| 4 | **Bank Views** | `bank-views-plugin` | `08fe5f8` | 3 | 2 | 0 | 1 | — |
| 5 | **Build Guard** | `build-guard-plugin` | `ef84e92` | 1 | 0 | 0 | 1 | — |
| 6 | **Return Sets** | `return-sets-plugin` | `c42fa20` | 6 | 2 | 1 | 3 | — |
| 7 | **Player Compare** | `player-compare-plugin` | `55d6c36` | 1 | 0 | 0 | 1 | — |
| **Total** | **All 7 Owned Plugins** | — | — | **66** | **16** | **19** | **31** | Shared kit: `task-8a8e23d2` (`RUNELITE-523`) |

### Known Board Screenshot Offenders Verified in Code (2026-11-20 & 2026-11-21)

1. **Combat & Skilling Vitals — Goal & Session Prose Lines (`LiveSection.java:392-395, 444-448` & `GoalsPage.java:350-365`):** Renders wrapped `WrapLabel` sentences (`"Goal Magic level 55: 345 xp to go (100%), no rate yet (session)..."`) instead of a single `MeterBar` + aligned key/value rows.
2. **Combat & Skilling Vitals — Purple Old-Style Target Box (`CombatVitalsPanelOverlay.java:24-158`):** Extends stock RuneLite `OverlayPanel` (`ComponentConstants` brown/purple translucent ground + centred `TitleComponent` `"Forester"` + plain `LineComponent` `"8/17"`), with no `3 px` accent header, no HP bar, and no skill icons.
3. **Combat & Skilling Vitals — Skilling Card Active/Idle & Clean/Retro (`SkillingBadgeOverlay.java:13-40` + `SkillingBadgeRenderer.java:42-668`):** Draws stacked centred ribbons with `|`-delimited text (`"24 caught in 3m | 10.6k xp/h"`) and lacks the `SplashOverlay.java:111-127` `0.55f` dimmed-when-stopped Activity Card look (`"Not cutting"`). Must add `Card style = Clean / Retro` (default `Clean`).
4. **GIM Utilities — Banked XP & Item Compare (`CompareTab.java:643-663, 737-807, 828-834`):** Renders raw plain-text `<html><body style='width:175px'>` lines with zero `Ui.card()` containers, zero `SkillIconManager`/`ItemManager` icons, zero XP bars, and CSS `175px` (`~227 px` screen width) right-edge clipping.

---

## 2. Complete Surface-by-Surface Audit Table

### 2.1 GIM Utilities (`group-ironman-plugin` @ `d82619a`)

All paths below are relative to `src/main/java/com/vinnyvangogh/groupironman/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `GroupBoxOverlay` (+ `OverlayStyle`, `BoxIcons`, `BoxText`) | `GroupBoxOverlay.java:24-144`, `OverlayStyle.java:26-354` | `Overlay` (`PanelComponent` + custom `Block`s) | **Yes** *(Reference Standard)* | Gold-standard reference (`22,22,26,220` ground, `3 px` accent stripe, uppercase header + right `"N online"` badge, `7 px` state dots, `EventRow` with cached `BoxIcons` + `0.85x` dim timestamps). **Minor bug (`task-a111c0f7`):** empty-group onboarding row at `GroupBoxOverlay.java:129-135` caps `maxLines` so the shared secret / setup instruction can truncate with `".."` at narrow scales. |
| `PathStopOverlay` | `PathStopOverlay.java:25-84` | `Overlay` (`OverlayStyle` card) | **Partial** | Uses `OverlayStyle.frame` + `Header` + `Rule`, **but** `:55-58` wraps a 2-line prose stop description, and `:63-64` draws `7 px` amber dots instead of `ItemManager` / `BoxIcons` item icons on the needed-items rows. |
| `EventToastOverlay` | `EventToastOverlay.java:26-100` | `Overlay` (`OverlayStyle` banner) | **Partial** | Uses `OverlayStyle.frame` (`BANNER_WIDTH = 250`) + `Header`, **but** `:61-65` renders a 3-line wrapped prose sentence (`Row(...).lines(3)`) with no `BoxIcons` item/skill/boss icon beside the event. |
| `MemberMapMarkers` | `MemberMapMarkers.java:24-93` | `WorldMapPoint` markers | **Partial** | `markerImage()` (`:70-92`) paints every teammate with a single hardcoded orange dot (`255, 140, 40`) instead of each member's distinct Compare palette colour (`task-5fdfa0fc`). |
| `GroupIronmanPanel` — `Group` tab | `GroupIronmanPanel.java:638-915, 1768-1939` | Sidebar tab | **Yes** | Uses `Ui.card()`, painted `Arrow`, `7 px` state status, minimap `Orb`s (`:1768-1831`), `SmallItem` grids on `#3A3A3A` slot ground (`:1874-1938`), and 3-col `SkillIconManager` skill grid. |
| `BanksTabView` — `Banks` tab | `BanksTabView.java:26-165`, `GroupIronmanPanel.java:964-1050` | Sidebar tab | **Yes** | Persistent `IconTextField` search, member filter toggles, 5-col `36×32` `ItemManager` bank grid with stack counts and tooltips. |
| `StorageTabView` — `Storage` tab | `StorageTabView.java:25-164`, `GroupIronmanPanel.java:1052-1160` | Sidebar tab | **Partial** | 5-col `36×32` shared storage item grid is compliant, **but** the recent storage change history (`GroupIronmanPanel.java:1120-1158`) renders plain `GroupIronmanPanel.text()` HTML prose lines (`width:175px` CSS overflow, no `Ui.card()`, no item icons, no right-aligned timestamps). |
| `ShoppingTab` + `ShopCards` + `RequestCards` — `Shopping` tab | `ShoppingTab.java:45-827`, `ShopCards.java:24-192`, `RequestCards.java:23-224` | Sidebar tab | **Partial** *(Mostly Yes)* | Exemplary `Ui.card()` + `Arrow` + collapsed item-icon preview strip + `ShopCards.Bar` + pixel-measured `ShopCards.Wrap` (`:130-191`). **Violation:** `ShoppingTab.drawHistory()` (`:260-272`) renders uncarded plain text change lines. |
| `CompareTab` — `Compare` tab (`Banked XP`, `Item compare`, `Group`, `Bosses`) | `CompareTab.java:40-835` | Sidebar tab | **No** *(Board 11-20 Offender — `task-8f9e4bca`)* | **Major offender:** (1) `banked()` (`:643-663`) dumps raw `line()` HTML strings with zero cards, zero `SkillIconManager`/`ItemManager` icons, and zero XP `MeterBar`s; (2) `item()` (`:737-807`) dumps raw `line()` prose (`"can use it now, +12 vs..."`) with no item icon header card or member colour dots; (3) `group()` (`:667-677`) and `players()` boss/minigame rows (`:548-554`) are plain text lines; (4) `CompareTab.line()` (`:828-834`) uses `<body style='width:175px'>` (`~227 px` real width -> clips past `225 px` sidebar). |
| `GearTab` — `Gear` tab | `GearTab.java:28-192` | Sidebar tab | **No** | `:135-176` renders `"OK  ..."` and `"Missing  ..."` as raw `GroupIronmanPanel.text()` HTML prose lines on `DARK_GRAY_COLOR` with zero `Ui.card()` containers, zero `ItemManager` slot/item icons, and `width:175px` CSS overflow. |
| `GroupIronmanPanel` — `Activities` tab | `GroupIronmanPanel.java:1558-1629` | Sidebar tab | **No** | `Recent runs` (`:1590-1602`) and `drawPersonalBests` (`:1608-1629`) dump raw `text()` prose lines (`"NEW ..."`, `r.line()`) with zero `Ui.card()` containers, zero boss/minigame icons, and no aligned left-label / right-time rows. |
| `GroupIronmanPanel` — `Find` tab | `GroupIronmanPanel.java:1230-1295` | Sidebar tab | **Partial** | Item hits show `ItemManager` icons, **but** holder breakdowns and empty/recent lines use uncarded `text()` HTML prose (`width:175px` overflow) instead of `Ui.card()` per matched item with aligned `[dot] Member` / `Right count (Bank / Inv)` rows. |
| `GroupIronmanPanel` — `Log` tab | `GroupIronmanPanel.java:1631-1694` | Sidebar tab | **Partial** | `logRow()` (`:1672-1694`) shows item/skill icons, **but** packs `<b>member</b> prose (ago)` into `<body style='width:148px'>` multi-line HTML labels directly on `DARK_GRAY_COLOR` instead of carded section blocks with single-line fitted rows and right-aligned dim timestamps. |
| `GroupSettingsTab` + `QuickSettings` — `Settings` tab & top fold | `GroupSettingsTab.java:37-596`, `QuickSettings.java:20-96` | Sidebar tab | **Partial** | `QuickSettings` uses a clean foldable card, **but** `GroupSettingsTab.collapsible()` (`:522-549`) uses uncarded `"+ "`/`"- "` text `JButton`s instead of `FoldCard` + painted `Arrow`; `drawHeader` (`:197-232`), `drawHistory` (`:417-429`), and `drawGrid` (`:471-505` `"yes"/"no"/"?"` text cells) are uncarded plain text with `width:175px` HTML labels (`GroupIronmanPanel.java:1721-1724`). |

---

### 2.2 Combat & Skilling Vitals (`combat-vitals-plugin` @ `d0672b4`)

All paths below are relative to `src/main/java/com/vinnyvangogh/combatvitals/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `CombatVitalsPanelOverlay` | `CombatVitalsPanelOverlay.java:24-158` | `OverlayPanel` | **No** *(Board 11-20 Offender — `task-56a45b72`)* | **Purple old-style target box (`"Forester 8/17"`):** Extends stock `OverlayPanel` with default brown/purple `PanelComponent` background, centred `TitleComponent`, and plain `LineComponent`s (`:75-152`). Missing `OverlayStyle` (`22,22,26,220` ground, `3 px` accent stripe, right-aligned combat level), missing HP `BarRow`, and stat comparison rows (`:112-151`) have no `SkillIconManager` icons. |
| `SkillingBadgeOverlay` + `SkillingBadgeRenderer` | `SkillingBadgeOverlay.java:13-40`, `SkillingBadgeRenderer.java:42-668` | `Overlay` | **No** *(Board 11-21 Ruling — `task-f80193c7`)* | Draws stacked full-bleed coloured ribbons with centred text and `\|`-joined columns (`"24 caught in 3m \| 10.6k xp/h"`, `"75 Woodcutting: 18,420 xp (41m)"`). Missing `OverlayStyle` Activity Card look, missing left-label / right-value row grid, and missing `0.55f` dimmed-when-stopped state (`"Not cutting"`). Must become `Card style = Clean / Retro` (default `Clean`, current renderer kept as `Retro`). |
| `SplashOverlay` | `SplashOverlay.java:37-473` | `Overlay` | **Partial** *(Dimming Model — `task-f80193c7`)* | Establishes the `0.55f` `AlphaComposite` idle dimming (`:111-127`) and `3 px` left accent stripe (`:151-155`), **but** uses bespoke `BACK` (`DARKER_GRAY` `8 px` rounded rect) instead of shared `OverlayStyle` (`22,22,26,220`), enables global `KEY_ANTIALIASING_ON` without `VALUE_TEXT_ANTIALIAS_OFF` (`:148`), and packs prose/pipe strings into single-text `Row`s (`:218` `"Burrowed: crawl through the cave"`, `:261` `bonusLine`, `:281` `"Logout in ... \| Casting ..."`) instead of aligned left-label / right-value rows. |
| `AggressionOverlay` | `AggressionOverlay.java:19-56` | `OverlayPanel` | **No** | Extends stock `OverlayPanel` (`TitleComponent` + `LineComponent` brown/purple box) and renders prose sentence `"NPCs are no longer aggressive here"` (`:48`) with no `3 px` accent stripe, no countdown `BarRow`, and no icon. |
| `CombatVitalsOverheadOverlay` | `CombatVitalsOverheadOverlay.java:33-425` | `Overlay` (Actor HUD) | **Yes** | Crisp `1 px`-bordered overhead HP bar + shadowed text anchored to actor height; ensure `VALUE_TEXT_ANTIALIAS_OFF` is explicitly set before text draw. |
| `GameHealthBarOverlay` | `GameHealthBarOverlay.java:20-124` | `Overlay` (Widget HUD) | **Yes** | Clean additive readout over native HUD health/status bars with shadowed bitmap font. |
| `PillarOverlay` + `PillarPainter` | `PillarOverlay.java:20-168`, `PillarPainter.java:21-407` | `Overlay` (Screen-edge HUD) | **Yes** | Clean vertical HP/Prayer/Spec/Skilling pillars with dark tracks and crisp ticks. |
| `NextSpotOverlay` | `NextSpotOverlay.java:24-160` | `Overlay` (Scene) | **Yes** | Clean polygon/tile highlight + shadowed label for next skilling node. |
| `ForestryHighlightOverlay` | `ForestryHighlightOverlay.java:19-93` | `Overlay` (Scene) | **Yes** | Clean hull/tile highlight for active Forestry events. |
| `AggressionAreaOverlay` | `AggressionAreaOverlay.java:19-86` | `Overlay` (Scene) | **Yes** | Clean aggression boundary lines on ground tiles. |
| `GemstoneCrabArrowOverlay` | `GemstoneCrabArrowOverlay.java:17-70` | `Overlay` (Scene) | **Yes** | Clean directional arrow/marker for Gemstone Crab tunnel. |
| `LiveSection` (`VitalsSidePanel` — `Live` tab) | `LiveSection.java:41-635` | Sidebar tab | **No** *(Board 11-20 Offender — PR #78 / `task-3340bbc9`)* | **Major offender on `main`:** `combatGoals` (`:394`), `skillGoals` (`:447`), `combatPeriods` (`:392`), `skillPeriods` (`:445`), and `skillLines` (`:444`) render `WrapLabel` prose walls (`"Goal Magic level 55: 345 xp to go (100%), no rate yet (session)..."`); `GainRow` (`:562-610`) lacks `SkillIconManager` icons; skilling card collapses to `"Not skilling"` on stop instead of staying visible in a dimmed `Paused` state. |
| `GoalsPage` (`VitalsSidePanel` — `Goals` tab) | `GoalsPage.java:37-401` | Sidebar tab | **Partial** | Uses `Card` + `MeterBar` + `progressRows`, **but** `detail()` (`:350-365`) falls back to prose `"345 xp to go (100%), 0 xp/hr..."` when inactive, and goal cards lack `SkillIconManager` / `ItemManager` icons in card headers. |
| `MaxHitPage` (`VitalsSidePanel` — `Max Hit` tab) | `MaxHitPage.java:39-420` | Sidebar tab | **Partial** | Equipment paper-doll and controls use `Card`s, **but** the `Result` card (`:410-414`) dumps 4 metrics into one `<br>`-joined `<html>` `JLabel` instead of aligned `KeyValueRow`s, and lacks style/skill icons. |
| `VitalsSidePanel` (`Settings` / Presets / `LookPreview`) | `VitalsSidePanel.java:56-985`, `LookPreview.java:21-190` | Sidebar shell & Settings tab | **Partial** | Good `Segment` tab strip (`:854-889`), `MeterBar` (`MeterBar.java:16-98`), and `FoldCard`; **violations:** `drawPreview()` (`:559-585`) renders preset diffs (`"setting: old -> new"`) as plain wrapped lines instead of `KeyValueRow`s; `LookPreview` (`:21-190`) previews the old skilling ribbon rather than matching the selected `Clean / Retro` style; `Card` headers lack `3 px` left accent stripe parity. |
| `GuideCard` | `GuideCard.java:20-131` | Sidebar helper card | **Partial** | Wrapped inside a `Card`, **but** renders multi-sentence prose blocks instead of compact bullet/key-value tips folded behind a `FoldCard` header. |

---

### 2.3 Quest Route (`questpath-plugin` @ `0740a03`)

All paths below are relative to `src/main/java/com/vinnyvangogh/questpath/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `QuestpathOverlay` + `OverlayTheme` + `OverlayRow` | `QuestpathOverlay.java:29-380`, `OverlayTheme.java:28-347`, `OverlayRow.java:22-753` | Shared overlay engine | **No** | **(1) Legacy stone/gold frame:** `GROUND (16,14,11)`, `GROUND_TOP (40,36,28)`, `EDGE (93,82,58)` double border + underlined title (`OverlayTheme.title`) instead of `OverlayStyle` (`22,22,26,220` + `3 px` left accent stripe + right header badge). **(2) Blurred bitmap text:** `OverlayTheme.prepare` enables `KEY_TEXT_ANTIALIASING_ON` on OSRS pixel fonts. **(3) Prose primitive:** `OverlayRow.note(...)` encourages multi-line wrapped sentences across all 8 panel overlays. |
| `NextQuestOverlay` | `NextQuestOverlay.java:25-241` | `QuestpathOverlay` | **No** | Legacy stone frame; wrapped prose `OverlayRow.note` at `:69, 77, 193, 200, 227, 237`; route progress text uses `"N to go"` instead of header badge + `BarRow`; step/item rows lack quest/item icons. |
| `PickupsOverlay` | `PickupsOverlay.java:21-144` | `QuestpathOverlay` | **No** | Legacy stone frame; wrapped prose `OverlayRow.note` at `:69, 130`; pickup rows lack `ItemManager` item icons. |
| `NeededItemsOverlay` | `NeededItemsOverlay.java:25-283` | `QuestpathOverlay` | **No** | Legacy stone frame; wrapped prose `OverlayRow.note` at `:122, 192, 203, 247`; item shortfall rows lack `ItemManager` icons and compact header progress badge. |
| `ShopRouteOverlay` | `ShopRouteOverlay.java:26-217` | `QuestpathOverlay` | **No** | Legacy stone frame; wrapped prose `OverlayRow.note` at `:178, 201, 211`; shop stop items lack `ItemManager` icons. |
| `DiaryRouteOverlay` | `DiaryRouteOverlay.java:24-170` | `QuestpathOverlay` | **No** | Legacy stone frame; wrapped prose `OverlayRow.note` at `:77, 95, 103, 113, 117` (entire diary task sentences wrapped across 3–4 lines instead of `[diary icon] Area · Tier` + fitted task / right distance). |
| `GrandExchangeOverlay` | `GrandExchangeOverlay.java:26-331` | `QuestpathOverlay` | **No** | Legacy stone frame; wrapped prose `OverlayRow.note` at `:135, 162, 185, 293`; buy/queued rows lack `ItemManager` icons and offer fill `BarRow`s. |
| `CombatXpOverlay` | `CombatXpOverlay.java:22-148` | `QuestpathOverlay` | **No** | Legacy stone frame; combat delta rows lack `SkillIconManager` icons and combat-level progress `BarRow`. |
| `BuildRulesOverlay` | `BuildRulesOverlay.java:22-265` | `QuestpathOverlay` | **No** | Legacy stone frame; cap/goal rows lack `SkillIconManager` icons and headroom `BarRow`s. |
| `BankListOverlay` | `BankListOverlay.java:25-181` | `Overlay` (Bank HUD) | **No** | Uses legacy `OverlayTheme` stone/gold frame (`TEXT_ANTIALIAS_ON`) and lacks `ItemManager` icons + `OverlayStyle` header. |
| `FloatingNoteOverlay` | `FloatingNoteOverlay.java:24-175` | `Overlay` (Toast/World) | **Partial** | Uses legacy `OverlayTheme` stone/gold frame and `TEXT_ANTIALIAS_ON` instead of `OverlayStyle` `BANNER_WIDTH` toast card with `ItemManager` icon. |
| `ShopItemOverlay` | `ShopItemOverlay.java:32-288` | `WidgetItemOverlay` | **Partial** | Clean slot outline + hover `Tooltip`, **but** calls `OverlayTheme.prepare` (`TEXT_ANTIALIAS_ON` blurs small bitmap count). |
| `BankNeedsOverlay` | `BankNeedsOverlay.java:38-230` | `WidgetItemOverlay` | **Partial** | Clean above-slot count (`:162-175`) + hover `Tooltip`, **but** inherits `OverlayTheme.prepare` (`TEXT_ANTIALIAS_ON`) and legacy `OverlayTheme.GOOD` token. |
| `GroundItemOverlay` | `GroundItemOverlay.java:35-404` | `Overlay` (Scene) | **Partial** | Clean ground label + arrow + hover, **but** inherits `OverlayTheme.prepare` (`TEXT_ANTIALIAS_ON`). |
| `DropTargetOverlay` | `DropTargetOverlay.java:32-252` | `Overlay` (Scene) | **Partial** | Clean NPC hull/label highlight, **but** inherits `OverlayTheme.prepare` (`TEXT_ANTIALIAS_ON`). |
| `LampOverlay` | `LampOverlay.java:46-232` | `Overlay` (Widget HUD) | **Partial** | Clean translucent wash + rank outline + hover `Tooltip` over XP lamp skill grid; align colours and `TEXT_ANTIALIAS_OFF` with standard tokens. |
| `BankButton` & `GrandExchangeButton` | `BankButton.java:28-223`, `GrandExchangeButton.java:97-554` | Native `Widget` buttons | **Yes** | Native OSRS sprites (`195/196`, `777`), dynamic collision avoidance (`BankButtonSlots.pick`), clean sentinel search list. |
| `BankTabLayout` | `BankTabLayout.java:47-598` | Native `Widget` bank grid | **Partial** | Clean 8-col bank grid with native sprites (`1217`/`1216`) and shadowed counts; align section heading colours with standard tokens (note `BACKLOG.md:82` Hub compliance caveat on `slot.setAction` at `:490-508`). |
| `QuestpathPanel` + `Ui` — Shell & `QuickSettingsPanel` | `QuestpathPanel.java:94-875`, `Ui.java:25-186`, `QuickSettingsPanel.java:53-222`, `CollapsibleGroup.java:31-227` | Sidebar shell | **Partial** | Good async `SpriteManager` `MaterialTab` + `CardLayout` swap (`:563-597`) and painted `Chevron` (`CollapsibleGroup.java:172-226`), **but:** (1) zero `DARKER_GRAY_COLOR` `Card` containers (`Ui.heading` `:123-129` just underlines text on flat `DARK_GRAY_COLOR`); (2) `Ui.wrap` (`:53-56`) uses CSS `<body style='width:150px'>` instead of pixel-measured `Wrap`; (3) `QuickSettingsPanel.java:156` uses Unicode `'↓'` (`"All settings ↓"` — missing glyph in OSRS small font!). |
| `QuestpathPanel` — `Combat` tab (`combatBlock`, `lockedGearSection`, `ceilingBlock`, `costBlock`, `buildRulesSection`, `BuildRulesEditor`) | `QuestpathPanel.java:1071-1092, 1707-2327, 4467-4745`, `BuildRulesEditor.java:45-188` | Sidebar tab | **No** | Flat uncarded sections; `combatBlock` (`:4477-4484`) uses raw `JProgressBar` instead of `MeterBar`; `ceilingBlock` (`:4497-4542`), `costBlock` (`:4552-4588`), and `buildRulesBlock` (`:4725-4744`) have **zero `SkillIconManager` icons**; `itemListSection` (`:2155-2173`) lists locked gear as plain text names with **zero `ItemManager` icons**; `styleRow` (`:1916-1973`) stacks vertical labels instead of compact `Card` + `KeyValueRow`s. |
| `QuestpathPanel` — `Quests` tab + `SetupPanel` | `QuestpathPanel.java:1108-1164, 3163-3883`, `SetupPanel.java:46-338` | Sidebar tab | **No** | **(1) `SetupPanel.java:115-137, 209-229`:** unstyled default-font `JRadioButton`/`JCheckBox`, and `limitRow` (`FlowLayout` with `62 px` label + `JComboBox("Stop at level")` + `JSpinner(99)`) overflows `225 px` horizontally! **(2) `routeProgress` (`:3206-3224`):** `"4 of 21 done · 17 to go"` prose + raw `JProgressBar` instead of `MeterBar`. **(3) `routePartialBlock` (`:3361-3385`), `diaryRouteBlock` (`:3410-3478`), `diaryJournalBlock` (`:3523-3603`):** flat uncarded plain-text lists with wrapped prose notes. |
| `QuestpathPanel` — `Items` tab | `QuestpathPanel.java:2403-3146` | Sidebar tab | **No** | Zero `DARKER_GRAY_COLOR` `Card` containers and **zero `ItemManager` item icons** across `pickups` (`:2443-2450`), `grandExchangeBlock` (`:2615-2700`), `EVERYTHING YOU NEED` (`:2482-2510`), and `BY QUEST` (`:2517-2575`); `skipRow` (`:3000-3004`) renders raw `<html>` prose destination sentences. |
| `QuestpathPanel` — `Skills` tab | `QuestpathPanel.java:4120-4318` | Sidebar tab | **No** | Flat uncarded layout, **zero `SkillIconManager` icons**, no `MeterBar` showing `currentXp + readyQuestXp` toward target level, and wrapped `note()` prose at `:4220, 4277`. |
| `QuestpathPanel` — `Group` tab | `QuestpathPanel.java:1184-1685` | Sidebar tab | **No** | Heavy plain-text dump: `itemSplitBlock` (`:1363-1427`), `groupShoppingBlock` (`:1466-1590`), `flagged` (`:1290-1312`), and `doneBySome` (`:1323-1345`) stack indented text sentences (`"  Alice gets 3"`, `"  Held: ..."`, `"  Get: ..."`) on flat `DARK_GRAY_COLOR` with **zero `Ui.card()` folds, zero `ItemManager` icons, and zero `MeterBar`s** (contrast directly with GIM's `ShoppingTab`/`ShopCards`!). |
| `QuestpathPanel` — `Sync` tab & `OverlaySettingsPanel` (`View` tab) | `QuestpathPanel.java:4625-4711`, `OverlaySettingsPanel.java:64-461` | Sidebar tabs | **Partial** | `Sync` uses `grid()` key/value rows (`:4648-4690`) but sits uncarded with `note()` prose lines; `OverlaySettingsPanel` has clean `CollapsibleGroup` hierarchy + painted `Chevron`, **but** groups sit on flat `DARK_GRAY_COLOR` instead of `Card`s. |

---

### 2.4 Bank Views (`bank-views-plugin` @ `08fe5f8`)

All paths below are relative to `src/main/java/com/vinnyvangogh/bankviews/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `GroupedBankRenderer` | `GroupedBankRenderer.java:28-465` | Native `Widget` bank grid | **Yes** | Cleanly rearranges native bank item widgets under shadowed OSRS font section headers + `1 px` divider rules without touching withdraw click behaviour. |
| `BankViewsPlugin` (Bank / Shared Storage toggle button) | `BankViewsPlugin.java:1268-1371` | Native `Widget` button | **Yes** | Uses native button sprites (`UNKNOWN_BUTTON_SQUARE_SMALL` / `_SELECTED`) with real `ItemID` icon per view; add dynamic row X-collision check (`BankButtonSlots` pattern) so it never overlaps Return Sets / Quest Route buttons. |
| `BankViewsPanel` | `BankViewsPanel.java:45-845` | `PluginPanel` | **No** | **(1) Unicode status dot:** `statusDot` (`:156-162, 809, 818`) uses `"● "` / `"○ "` strings instead of a painted `7 px` state dot inside an accent-striped status card. **(2) Mixed system fonts:** uses `FontManager.getDefaultFont()` / `getDefaultBoldFont()` (`:148, 158, 165, 244, 312, 414`) instead of OSRS `FontManager.getRunescapeSmallFont()` / `getRunescapeBoldFont()`. **(3) Mode cards (`:222-286`):** raw `JRadioButton`s + `<div style='width:150px'>` HTML prose descriptions with **zero `ItemManager` view icons** (despite `BankViewsPlugin:1312-1336` already mapping every `View` to an `ItemID`!). **(4) Preview & Help (`:302-445`):** `previewPanel` lacks item icons / value `MeterBar`s, and `"How it works"` is a static `Color.GRAY` prose wall instead of a collapsed `FoldCard`. |

---

### 2.5 Build Guard (`build-guard-plugin` @ `ef84e92`)

All paths below are relative to `src/main/java/com/vinnyvangogh/buildguard/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `BuildGuardPartyPanel` | `BuildGuardPartyPanel.java:18-122` | `PluginPanel` | **No** | **100% plain-text HTML dump** (Javadoc `:16` literally states `"Text only"`): (1) every helper (`line`, `heading`) wraps strings in `<html><body style='width:180px'>` (`:112-121`), which Swing CSS scales by `1.3x` to **`~234 px` > `225 px` sidebar**, clipping text at the right edge; (2) zero `DARKER_GRAY_COLOR` `Card`s or `3 px` accent headers; (3) zero `SkillIconManager` icons or headroom `MeterBar`s on member build caps; (4) `"Who has what"` (`:85-108`) dumps comma-separated item prose instead of `ItemManager` icons + aligned member holder rows. *(No in-game `Overlay` classes exist in `build-guard-plugin` yet.)* |

---

### 2.6 Return Sets (`return-sets-plugin` @ `c42fa20`)

All paths below are relative to `src/main/java/com/vinnyvangogh/returnsets/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `ReturnSetsOverlay` + `OverlayTheme` + `OverlayRow` | `ReturnSetsOverlay.java:23-188`, `OverlayTheme.java:28-218`, `OverlayRow.java:22-364` | `Overlay` | **No** | Uses legacy warm-stone gradient `OverlayTheme` (`GROUND 16,14,11`, `EDGE 93,82,58`, underline `OverlayTheme.title` with no `3 px` left accent stripe or right header badge) and `OverlayRow.note(...)` wrapped prose sentences (`:108, 118, 169`). |
| `GrandExchangeSetupOverlay` | `GrandExchangeSetupOverlay.java:35-417` | `Overlay` (GE Widget HUD) | **No** | **(1) Tofu-box Unicode glyphs:** draws `\u2714` (`✔`), `\u2022` (`•`), and `\u00d7` (`×`) at `:210, 229, 236, 243, 248, 283, 289, 295, 299` using `FontManager.getRunescapeBoldFont()`, which lacks `\u2714` and `\u2022`! **(2) Prose badge:** crams `"You need: 425 (Click [...] or +100 ×4 +25)"` into a neon green (`0, 255, 128`) pill that overflows the GE setup pane. |
| `BankItemOverlay` | `BankItemOverlay.java:32-298` | `Overlay` (Bank Widget HUD) | **Partial** | Good ghost-slot & highlight concept, **but** `:186` draws unshadowed white text (`g.drawString` with no `1 px` black shadow), omits `VALUE_TEXT_ANTIALIAS_OFF`, and uses neon cyan (`0, 220, 255`) instead of standard `WARN` / `GOOD` / `DANGER` tokens. |
| `GrandExchangeButton` | `GrandExchangeButton.java:24-367` | Native `Widget` button | **Yes** | Clean native sprite `195/196` + `777` button placed cleanly left of Quest Route (`X = 432`). |
| `BankGearButtons` | `BankGearButtons.java:31-704` | Native `Widget` buttons | **Yes** | Clean native sprite `195/196` + `777/778` + `BANK_SEARCH` buttons; add dynamic row X-collision check so `x = 305, 330, 355` never collide with other bank-header plugins. |
| `ReturnSetsPanel` | `ReturnSetsPanel.java:59-2181` | `PluginPanel` | **No** | **(1) Widespread emoji & non-ASCII glyphs in OSRS bitmap font (renders tofu boxes):** `"🥋 Equipment"` (`:365`), `"🎒 28-Slot Bag"` (`:370`), `"✔ READY TO RETURN"` (`:794`), `"📦 READY TO WITHDRAW"` (`:800`), `"❌ REGEAR SHORTFALL"` (`:806`), `"☠ 1 Death Cost"` (`:841`), `"⚠ Bank not scanned"` (`:851`), `"📦 Box set active"` (`:862`), `"🔒"` / `"🔓"` (`:1083, 1496`), `"•"` (`:834, 836`), `"…"` (`:1454`). **(2) ASCII art headers:** `"--- Supply Quantities ---"` (`:536`) and `"--- Rune Pouch Runes ---"` (`:960`) instead of `FoldCard` / `Card` with `3 px` accent stripe. **(3) Status banner (`:311-349, 790-880`):** 6 stacked `<html>` prose labels instead of an accent-striped Readiness Card with a `MeterBar` + `KeyValueRow`s. **(4) Hardcoded 8-char truncation (`:1452-1455`):** cuts supply names to `substring(0, 8) + "…"` instead of pixel-measured layout. |

---

### 2.7 Player Compare (`player-compare-plugin` @ `55d6c36`)

All paths below are relative to `src/main/java/com/vinnyvangogh/playercompare/`.

| Surface / Class | `file:line` | Kind | Compliant? | Violations & Findings |
| --- | --- | --- | --- | --- |
| `PlayerComparePanel` | `PlayerComparePanel.java:49-901` | `PluginPanel` | **No** | **(1) Swing `JTabbedPane` (`:124`):** uses stock L&F tab chrome instead of `SegmentedTabs`. **(2) Non-OSRS derived system fonts (`:60-65`):** uses `deriveFont(11f)` / `deriveFont(10f)` instead of `FontManager.getRunescapeSmallFont()` / `getRunescapeBoldFont()`. **(3) Unicode `"Σ"` & `"…"` (`:77, 562`):** uses Greek `"Σ"` on the Overall tile instead of the game's Overall icon/sprite and `"…"` instead of `".."`. **(4) Uncarded roster & comparison lists:** uses raw `JScrollPane(JList)` (`:98`) instead of player chips/rows with painted `7 px` `Palette` dots inside a `Card`; Bosses/Clues/Activities (`:500-620`) and Leaderboard rows (`:833-900`) have **zero boss/clue sprites or icons**, zero `DARKER_GRAY_COLOR` `Card`s with `3 px` accent headers, and zero relative score `MeterBar`s. *(No in-game `Overlay` classes exist in `player-compare-plugin`.)* |

---

## 3. Ready-to-Run StayPoint Fix Task Briefs (All 7 Plugins)

> **Execution Order:** Land the shared vendored UI kit in **`task-8a8e23d2` (`RUNELITE-523`)** first (or vendor its `OverlayStyle` + `PanelStyle` primitives directly from `runelite-plugin-dev`), then run the 7 plugin fix tasks below in parallel across their respective plugin repositories. Each brief below is formatted for direct `create_task` submission, including the mandatory `## Spec interview` section.

---

### Brief 1 — GIM Utilities (`group-ironman-plugin`)

```markdown
Name: Bring remaining GIM Utilities overlays and sidebar tabs (`PathStop`, `EventToast`, `Compare`, `Gear`, `Storage`, `Activities`, `Find`, `Log`, `Settings`) to `docs/overlay-standard.md`
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/group-ironman-plugin
Branch: main
Push-Policy: pr

## Dependencies & In-Flight Coordination
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)
- Check git log / open PRs first and build cleanly on top of:
  - `task-8f9e4bca` (`RUNELITE-514` — `CompareTab` Banked XP, Item compare, Bosses)
  - `task-a111c0f7` (`GroupBoxOverlay` empty-box secret line cutoff)
  - `task-5fdfa0fc` (`MemberMapMarkers` Compare palette colours)

## Fixes Required (`file:line` vs `origin/main` `d82619a`)
1. **Eliminate the `<body style='width:175px'>` CSS overflow trap (`GroupIronmanPanel.java:1721-1724`, `CompareTab.java:828-834`):**
   - Replace `GroupIronmanPanel.html()` (`width:175px` CSS = `~227 px` screen width > `225 px` sidebar) with pixel-measured `ShopCards.Wrap` (`<= 185 px` inside cards, `<= 197 px` outside cards) for 1-2 line empty/setup hints, and `KeyValueRow` (`BorderLayout` / `GridBagLayout` with `minimumSize(0, h)`) for all data rows.
2. **In-Game Overlays (`PathStopOverlay.java:25-84`, `EventToastOverlay.java:26-100`, `GroupBoxOverlay.java:129-135`):**
   - `PathStopOverlay.java:55-65`: Replace 2-line prose stop description + `7 px` state dots with single-line `[shop/monster badge] Stop` / `distance` row + `BoxIcons.item(itemId)` rows (`[14px item icon] Item name` left, `have / need` right).
   - `EventToastOverlay.java:61-65`: Add `BoxIcons` event icon (`ItemManager` / `SkillIconManager` / boss badge) on the left and render `[icon] Member` + single-line fitted detail + right-aligned value/tier instead of a 3-line wrapped prose paragraph.
   - `GroupBoxOverlay.java:129-135` (if `task-a111c0f7` not yet merged): Ensure empty-box onboarding rows never truncate the group secret or setup key at any `BoxSize` scale.
3. **`CompareTab` (`CompareTab.java:40-835` — verify/complete alongside `task-8f9e4bca`):**
   - `banked()` (`:643-663`): Render one `FoldCard` per skill (`[16px SkillIconManager icon] SKILL` left, `cur -> target` right, `MeterBar` showing `+xp` progress, expandable `ItemManager` source rows `[item icon] Name xQty` / `+xp`).
   - `item()` (`:737-807`): Render an item header `Ui.card()` (`36x32` `ItemManager` icon, item name, equipment slot badge) + one `KeyValueRow` per member (`[7px member palette dot] Member` left, semantic verdict `+12 vs Rune scim` / `Need 60 Atk` / `Owned` right).
   - `group()` (`:667-677`) & `players()` boss/minigame rows (`:548-554`): Put inside `Ui.card()`s with aligned `KeyValueRow`s and boss/activity icons (`BoxIcons`).
4. **`GearTab` (`GearTab.java:135-176`):**
   - Replace plain `"OK  ..."` / `"Missing  ..."` text lines with `Ui.card()` per member/slot group, `ItemManager` item icons, and right-aligned status (`OK` in `GOOD`, `Missing` / holder name in `WARN`/`DANGER`).
5. **`StorageTabView` (`GroupIronmanPanel.java:1120-1158`), `ShoppingTab.drawHistory` (`:260-272`), `Activities` (`:1558-1629`), `Find` (`:1230-1295`), `Log` (`:1631-1694`), and `GroupSettingsTab` (`:197-232, 417-549`):**
   - Wrap storage changes, shopping changes, recent runs, personal bests, find results, and log sections in `Ui.card()` containers with `3 px` accent headers.
   - Convert `logRow` (`:1672-1694`) and storage change rows to `[icon] Member · detail..` + right-aligned dim timestamp (`ago`), full text in hover tooltip.
   - Convert `Activities` (`Recent runs` & `Personal bests`) to boss-icon `FoldCard`s with `[dot] Member` / right-aligned kill time (`PB` highlighted in gold).
   - In `GroupSettingsTab.java:522-549`, replace `"+ "`/`"- "` text `JButton`s with `Ui.card()` + `GroupIronmanPanel.Arrow`, and replace `"yes"/"no"/"?"` text cells in `Who posts what` (`:471-505`) with crisp painted `7 px` status dots (`GOOD` / `DANGER` / `MUTED`) + tooltips.

## Hub & Config Invariants
- Keep `version=1.0.0` and `build=standard` in `runelite-plugin.properties`.
- Never rename or remove any key in `GroupIronmanConfig` (`ConfigKeysTest` freezes them).
- Run `python3 tools/tokens.py --check` and keep main Java tokens strictly `< 198,000` (consolidate helpers into `Ui.java` / `ShopCards.java` so net token delta stays flat or negative!).
- Pass `./gradlew test` including `HubRulesTest` and `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Write headless Swing layout tests first asserting that across all 9 tabs (`Group`, `Banks`, `Storage`, `Shopping`, `Compare`, `Gear`, `Activities`, `Find`, `Log`, `Settings`) at `225 px` width with 5 long-named members and 999k item stacks, **zero** child components exceed the `209 px` viewport width and zero `"<html><body style='width:175px'>"` strings remain.
2. Write overlay render tests for `PathStopOverlay` and `EventToastOverlay` verifying `BoxIcons` icon slots and `TEXT_ANTIALIAS_OFF`.
3. Generate screenshots (`./gradlew test` / preview harness) using made-up placeholder names only (`"Iron Maple"`, `"Ember Fox"`, `"Moss Owl"` — never real account names):
   - `PathStopOverlay` and `EventToastOverlay` over both bright (desert/snow) and dark game backgrounds;
   - `Compare` (Banked XP + Item compare), `Gear`, `Activities`, `Log`, and `Settings` tabs at `225 px` width.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
```

---

### Brief 2 — Combat & Skilling Vitals (`combat-vitals-plugin`)

```markdown
Name: Bring all Combat & Skilling Vitals overlays (`CombatVitalsPanelOverlay`, `SkillingBadge` Clean/Retro, `SplashOverlay`, `AggressionOverlay`) and sidebar pages (`Live`, `Goals`, `MaxHit`, `Settings`) to `docs/overlay-standard.md`
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/combat-vitals-plugin
Branch: main
Push-Policy: pr

## Dependencies & In-Flight Coordination
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)
- Check git log / open PRs first so work integrates cleanly with:
  - `task-3340bbc9` (PR #78 — `LiveSection` goal bars, aligned period rows, Paused skilling state)
  - `task-56a45b72` (`RUNELITE-524` — `CombatVitalsPanelOverlay` smooth corner card + bundled NPC wiki stats)
  - `task-f80193c7` (`RUNELITE-521` — `SplashOverlay` + `SkillingBadge` Clean/Retro style)

## Fixes Required (`file:line` vs `origin/main` `d0672b4`)
1. **`CombatVitalsPanelOverlay` (`CombatVitalsPanelOverlay.java:24-158` — fixes `'Forester 8/17'` purple box):**
   - Stop using default stock `OverlayPanel` chrome (`TitleComponent` + `LineComponent`). Frame with `OverlayStyle` (`22, 22, 26, 220` ground, `3 px` left accent stripe in `DANGER`/`ACCENT`, uppercase target name left, combat level right).
   - Render target HP (and own HP when configured) as a `BarRow` (`8 / 17`, semantic green-to-red fill), never a bare fraction line.
   - Render offensive/defensive comparison stats as a compact icon-labelled row/grid using cached `SkillIconManager` icons (`Attack`, `Strength`, `Defence`, `Magic`, `Ranged`).
2. **Skilling Activity Card — `Clean / Retro` + Idle Dimming (`SkillingBadgeOverlay.java:13-40`, `SkillingBadgeRenderer.java:42-668`, `CombatVitalsConfig.java`):**
   - Append `@ConfigItem` enum `Card style` (`SkillingCardStyle.CLEAN` default, `SkillingCardStyle.RETRO` preserving today's `SkillingBadgeRenderer` verbatim).
   - In `CLEAN` mode, render the standard `OverlayStyle` Activity Card (§4 of `docs/overlay-standard.md`):
     - **Active (`1.0f` alpha):** `3 px` bright accent stripe (`GOOD #5CC85C`, or `WARN`/`DANGER` on full bag / spot moved), uppercase skill title left (`WOODCUTTING`), target/node right (`Yew`), `[skill icon] Rate` / `42.5k/h` row, `[item icon] Session` / `24 · Bag 9/28` row, and compact goal `BarRow` (`Lv 75 · 68% · ~26m`). Zero `|`-separated columns and zero `"x to go"` sentences.
     - **Stopped / Idle (`0.55f` `AlphaComposite.SrcOver`):** `MUTED` `#9A9AA2` accent stripe, right header badge `"Not cutting"` / `"Not fishing"` / `"Not mining"` / `"Idle"`, keeping session rows steady without layout jump until linger timeout expires.
   - Update `LookPreview.java:21-190` in the sidebar so the live preview reflects whichever of `Clean` or `Retro` is selected.
3. **`SplashOverlay` (`SplashOverlay.java:37-473`):**
   - Unify card ground and typography hints with `OverlayStyle` (`BACKGROUND = 22, 22, 26, 220`, `KEY_TEXT_ANTIALIASING = VALUE_TEXT_ANTIALIAS_OFF`), keeping the `0.55f` stopped-dimming behaviour (`:111-127`).
   - Replace single-string prose/pipe lines (`:218` `"Burrowed: crawl through the cave"`, `:261` `bonusLine`, `:281` `"Logout in ... | Casting ..."`) with clean left-label / right-value rows (`Tunnel` / `Crawl now`, `Magic bonus` / `-65 (splash)`, `Logout` / `18:42`, `Casting` / `12:04`).
4. **`AggressionOverlay` (`AggressionOverlay.java:19-56`):**
   - Migrate off stock `OverlayPanel` (`TitleComponent` + prose `"NPCs are no longer aggressive here"`) to an `OverlayStyle` card: `3 px` accent stripe (`GOOD` while active, `WARN` < 30s, `DANGER`/dimmed `"Expired"` when unaggressive), countdown `BarRow` (`Aggression` / `04:12`), and concise status row (`Status` / `Reset lines shown`).
5. **Sidebar Pages (`LiveSection.java:41-635`, `GoalsPage.java:37-401`, `MaxHitPage.java:39-420`, `VitalsSidePanel.java:559-585`, `GuideCard.java:20-131`):**
   - Ensure `LiveSection` (via PR #78 or follow-up) uses `MeterBar` (`Magic 55 · 76% · ~54m` + exact hover tooltip) for all combat/skill goals, aligned `KeyValueRow`s for `Session`/`Hour`/`Day`, `SkillIconManager` icons on `GainRow` (`:562`), `3 px` accent stripes on live cards, and keeps stopped skilling cards visible in dimmed `Paused` state until right-click `Reset session`.
   - `GoalsPage.java:350-365`: Replace inactive `"345 xp to go (100%)..."` prose fallback with `MeterBar` + `KeyValueRow`s, and add `SkillIconManager` / `ItemManager` icons to goal card headers.
   - `MaxHitPage.java:410-414`: Replace `<br>`-joined `<html>` `Result` label with aligned `KeyValueRow`s (`Max hit`, `Next +1 at`, `Accuracy`, `DPS`) inside an accent-striped `Card`.
   - `VitalsSidePanel.java:559-585` & `GuideCard.java`: Render preset preview diffs as `KeyValueRow`s (`Setting` left, `old -> new` right) and fold `GuideCard` prose behind compact `FoldCard` tips.

## Hub & Config Invariants
- Keep `version=1.3.0` and `build=standard` in `runelite-plugin.properties` (`@ConfigGroup("combat-vitals")` frozen; existing `keyName`s never renamed; new `skillingCardStyle` key appended only).
- Explicitly set `KEY_TEXT_ANTIALIASING = VALUE_TEXT_ANTIALIAS_OFF` on `CombatVitalsOverheadOverlay` text rendering as well.
- Run `python3 tools/tokens.py --check` (`< 195,000` tokens) and `./gradlew test` + `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Unit + headless rendering tests first:
   - `SkillingCardStyle.CLEAN` vs `RETRO` rendering test; verify `CLEAN` applies `0.55f` alpha composite and `"Not cutting"` badge when stopped and `1.0f` when active;
   - `CombatVitalsPanelOverlay` & `AggressionOverlay` render tests asserting zero `TitleComponent`/stock `OverlayPanel` brown background and verifying HP/timer `BarRow` clamping (`0`, `50%`, `100%`, overflow);
   - Headless `225 px` `VitalsSidePanel` width test across `Live`, `Goals`, `Max Hit`, and `Settings` asserting zero horizontal overflow and zero `"xp to go"` prose strings.
2. Screenshots (made-up names only, e.g. `"Cinder Wolf"`, over light desert/snow and dark cave backgrounds):
   - Target readout card (`Forester Lv 15`, `8/17` bar + icon stats);
   - Skilling card in `Clean` active (`Yew`), `Clean` dimmed idle (`Not cutting`), and `Retro` mode;
   - `SplashOverlay` active vs dimmed idle, and `AggressionOverlay`;
   - Sidebar `Live`, `Goals`, and `Max Hit` tabs at `225 px` width.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
- Q: Skilling card active/idle & legacy option? A (Board 2026-11-21): the splash card's dimmed look (rows dim when stopped/idle, bright when active; clean label/value rows, no prose) is the model for the skilling card. Dimmed = not currently doing the skill (e.g. 'not cutting'), bright = actively skilling. Keep today's skilling card as a selectable 'Retro' style (setting: Card style = Clean / Retro), default Clean.
```

---

### Brief 3 — Quest Route (`questpath-plugin`)

```markdown
Name: Migrate all Quest Route overlays (`OverlayTheme` + 10 HUD overlays) and 6-tab `QuestpathPanel` sidebar to `docs/overlay-standard.md`
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/questpath-plugin
Branch: main
Push-Policy: pr

## Dependencies
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)

## Fixes Required (`file:line` vs `origin/main` `0740a03`)
1. **Replace Drifted Stone/Gold `OverlayTheme` & Fix Blurred Bitmap Fonts (`OverlayTheme.java:28-347`, `QuestpathOverlay.java:29-380`, `OverlayRow.java:22-753`):**
   - Replace `GROUND (16,14,11)` / `GROUND_TOP (40,36,28)` / `EDGE (93,82,58)` double border and underlined `OverlayTheme.title` with the `OverlayStyle` frame (`BACKGROUND = 22, 22, 26, 220`, `8x6` padding, `3 px` left vertical accent stripe, uppercase bold title left, muted summary count/badge right, `1 px` `rgba(255,255,255,36)` section rules).
   - **Fix `OverlayTheme.prepare` (`:80-85`):** Set `KEY_TEXT_ANTIALIASING` to `VALUE_TEXT_ANTIALIAS_OFF` (fixes blurred pixel text across every panel, bank slot, shop slot, ground item, and drop overlay).
   - Add cached `IconCache` (`ItemManager` + `SkillIconManager` + `SpriteManager` quest/diary sprites with `IdentityHashMap` scaled-image cache and badge fallback).
2. **Eliminate Wrapped Prose (`OverlayRow.note`) Across All 10 HUD Overlays:**
   - `NextQuestOverlay.java:25-241`: Header `NEXT QUEST` + right `"4 / 21"`; quest row with quest icon; route `BarRow` (`19%` — replace `"17 to go"` prose); item/requirement rows with `ItemManager` / `SkillIconManager` icons; replace prose notes at `:69,77,193,200,227,237` with concise `Row(label, rightState)`.
   - `PickupsOverlay.java:21-144`: Add `ItemManager` icons per pickup; `[item icon] Item` left, `Quest name` / count right; remove prose notes (`:69,130`).
   - `NeededItemsOverlay.java:25-283`: Header `NEEDED ITEMS` + right `"12 left"`; `[item icon] Item` left, `have / need` right in semantic colour (`GOOD`/`WARN`/`DANGER`); remove prose notes (`:122,192,203,247`).
   - `ShopRouteOverlay.java:26-217`: Header `SHOP ROUTE` + right `"Stop 1/4"`; shop stop header + `[item icon] Item` / `buy qty` rows; dim card at `0.55f` if route paused/unplaceable; remove prose notes (`:178,201,211`).
   - `DiaryRouteOverlay.java:24-170`: Header `DIARY ROUTE` + right `"N left"`; `[diary sprite] Area · Tier` + single-line fitted task left, `tiles` distance right (full task/warnings in tooltip); remove multi-line prose notes (`:77,95,103,113,117`).
   - `GrandExchangeOverlay.java:26-331`: Header `GRAND EXCHANGE` + right `"N to buy"`; `[item icon] Item` + quantity/status right + offer fill `BarRow` for active slots; remove prose notes (`:135,162,185,293`).
   - `CombatXpOverlay.java:22-148`: Header `COMBAT XP` + right `"Lv N"`; combat progress `BarRow` + `[16px SkillIconManager icon] Skill target` left, `+delta · xp` right.
   - `BuildRulesOverlay.java:22-265`: Header `BUILD RULES` + right `"N active"`; `[16px SkillIconManager icon] Skill cur/cap` left, rule badge right + headroom `BarRow` on capped skills.
   - `BankListOverlay.java:25-181` & `FloatingNoteOverlay.java:24-175`: Restyle onto `OverlayStyle` card/toast (`BANNER_WIDTH = 250`) with `ItemManager` icons.
3. **Bring 6-Tab `QuestpathPanel` Sidebar to Standard (`QuestpathPanel.java:94-4913`, `Ui.java`, `QuickSettingsPanel.java`, `SetupPanel.java`, `BuildRulesEditor.java`, `OverlaySettingsPanel.java`):**
   - **Fix Unicode tofu glyph:** Replace `"All settings ↓"` in `QuickSettingsPanel.java:156` with painted `Arrow` icon or ASCII `"All settings"`.
   - **Fix `Ui.wrap` (`Ui.java:53-56`):** Replace `<body style='width:150px'>` CSS HTML with pixel-measured `Wrap` (`<= 185 px` inside cards) used only for 1-2 line empty/setup hints.
   - **Wrap every section across all 6 tabs in `DARKER_GRAY_COLOR` `Card` / `FoldCard` containers** with `3 px` accent stripes (preserving the `clearBodies`/`showBodies` visibility optimization around `removeAll()` so AWT mixing never stalls!).
   - **`SetupPanel.java:111-229` (Fix `225 px` horizontal overflow):** Style radio/check/combo/spinner controls with `FontManager.getRunescapeSmallFont()` in `Card`s; convert `limitRow` (`:209-229`) from overflowing 3-widget `FlowLayout` into a compact 2-row or `[16px skill icon + abbr] [compact Limit combo] [42px JSpinner]` layout guaranteed `<= 197 px`.
   - **`Combat` tab (`:1707-2327, 4467-4745`):** Replace `JProgressBar` in `combatBlock` (`:4477`) with `MeterBar`; add `SkillIconManager` icons to `ceilingBlock`, `costBlock`, and `buildRulesBlock`; convert `lockedGearSection` style readouts into `Card` + `KeyValueRow`s and render `itemListSection` (`:2155`) with `ItemManager` icons (or 3x5 equipment grid).
   - **`Quests` tab (`:3163-3883`):** Replace `routeProgress` `"4 of 21 done · 17 to go"` + `JProgressBar` (`:3209-3221`) with `MeterBar`; card `Next on your route`, `Outstanding`, `Partial runs`, `Quest verdicts` (foldable per status with count badge), `Diary route`, and `Diary journal`.
   - **`Items` tab (`:2403-3146`):** Add `ItemManager` icons to `Pickups`, `Grand Exchange list`, `Everything you need`, and `By quest` `FoldCard`s; replace `skipRow` HTML prose (`:3000`) with a compact Current Stop `Card` (`[item icon] Item`, `Stop` / `Shop`, `Skip` & `Stop route` buttons).
   - **`Skills` tab (`:4120-4318`):** Add `SkillIconManager` icon to picker + summary `Card` with `MeterBar` (current XP + ready quest XP + training gap toward target level) + foldable `Ready now` / `After more work` / `Off the table` cards.
   - **`Group` tab (`:1184-1685`):** Replace flat indented prose dumps in `itemSplitBlock` and `groupShoppingBlock` with `FoldCard`s, `ItemManager` icons, `MeterBar` progress bars, and `[dot] Member` / `right count` rows matching GIM's `ShopCards`.

## Hub & Config Invariants
- Keep `version=1.0.0` and `build=standard` in `runelite-plugin.properties`; preserve `OverlaySettingsPanelConfigParityTest` (`serverUrl` & `pairingToken` exemption) and all existing `QuestpathConfig` keys.
- **Token budget is critical on `questpath-plugin`:** check `python3 tools/tokens.py --check` before and after; deduplicate UI builders into `Ui.java` / shared kit so total tokens stay well under `200,000`.
- Run `./gradlew test` + `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Update/add tests first:
   - `OverlaySettingsPanelConfigParityTest` + new `QuestpathPanelWidthTest` rendering all 6 tabs + `SetupPanel` at `225 px` width and asserting `component.getBounds().getMaxX() <= 209` for every descendant and zero non-ASCII missing-glyph chars (`↓`, `▸`, `✔`, `…`);
   - Overlay snapshot render tests across all 8 `QuestpathOverlay` subclasses verifying `OverlayStyle` header/accent bar, `VALUE_TEXT_ANTIALIAS_OFF`, and zero `OverlayRow.Note` prose walls.
2. Screenshots (made-up names only, e.g. `"Pure Finch"`, `"Iron Reed"`):
   - All 8 HUD overlays over light and dark game terrain;
   - All 6 sidebar tabs (`Combat`, `Quests`, `Setup`, `Items`, `Skills`, `Group`, `Sync`, `View`) at `225 px` width.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
```

---

### Brief 4 — Bank Views (`bank-views-plugin`)

```markdown
Name: Bring `BankViewsPanel` sidebar and bank title-bar button slot handling to `docs/overlay-standard.md`
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/bank-views-plugin
Branch: main
Push-Policy: pr

## Dependencies
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)

## Fixes Required (`file:line` vs `origin/main` `08fe5f8`)
1. **Replace Unicode Dots & System Fonts in `BankViewsPanel` (`BankViewsPanel.java:45-845`):**
   - Remove Unicode `"● "` / `"○ "` strings (`:156-162, 809, 818`) and all `FontManager.getDefaultFont()` / `getDefaultBoldFont()` calls (`:148, 158, 165, 244, 312, 414`). Use `FontManager.getRunescapeSmallFont()` and `getRunescapeBoldFont()` exclusively (with headless test fallback).
2. **Restyle Header Status Banner as Standard Accent Card (`BankViewsPanel.java:140-215, 802-822`):**
   - Render top status card on `DARKER_GRAY_COLOR` with a `3 px` left accent stripe (`GOOD #5CC85C` when a grouped view is active, `MUTED #9A9AA2` when normal bank is active), painted `7 px` status dot, uppercase title (`BANK VIEWS`), right-aligned active mode badge, and full-width `Activate View` / `Restore Bank` button.
3. **Convert Radio Mode List to Compact Icon Mode Cards (`BankViewsPanel.java:220-290, 824-844`):**
   - Replace raw `JRadioButton` + `<div style='width:150px'>` wrapped prose cards with compact clickable `Card` rows:
     - Left: `24x22` `ItemManager` icon matching `BankViewsPlugin.iconForView` (`COINS` for Value Tiers, `NATURERUNE` for Alch, `RING_OF_DUELING_8` for Jewellery, `ABYSSAL_WHIP` for Setups, `SHARK` for Food, `RAMBLE_LUMBERJACK_HAT` for Skilling, `LEAGUE_BANKERS_NOTE` for Saved Setups, `TORVA_HELM` for BiS);
     - Centre: Bold view name + 1-line compact subtitle (`#9A9AA2`), full description on hover tooltip;
     - Left border: `3 px` `BRAND_ORANGE` accent bar when selected (dimmed at `0.55f` / disabled badge when turned off in config).
4. **Upgrade Bank Preview & Fold `"How it works"` (`BankViewsPanel.java:300-445`):**
   - Put `Preview` inside an accent-striped `Card` (`PREVIEW` left, `"Live bank"` / `"Last seen"` right badge), rendering each tier/group as a `KeyValueRow` (`Tier name` left, `item count · total gp` right) + compact `MeterBar` share of bank value (or top 5 `SmallItem` `22x20` icons per group).
   - Fold `"How it works"` (`:404-445`) into a collapsed-by-default `FoldCard` with painted `Arrow` and concise `KeyValueRow` bullets instead of a `Color.GRAY` prose paragraph.
5. **Co-Loaded Bank Title-Bar Button Slot Safety (`BankViewsPlugin.java:1268-1310`):**
   - Add dynamic title-bar neighbour collision detection (matching `Questpath`'s `BankButtonSlots.pick` pattern on `Bankmain.UNIVERSE` / `SharedBank.UNIVERSE`) so `BUTTON_X` steps left cleanly if Quest Helper, Quest Route, or Return Sets already occupy that coordinate.

## Hub & Config Invariants
- Keep `version=` (empty) and `build=standard` in `runelite-plugin.properties` (`BankViewsConfig.GROUP` and `SNAPSHOT_KEY` untouched).
- Run `python3 tools/tokens.py --check`, `./gradlew test`, and `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Headless Swing tests first:
   - Assert `BankViewsPanel` at `225 px` width has zero components exceeding `209 px`, zero Unicode `"●"`/`"○"` characters, and zero non-OSRS `Dialog`/`SansSerif` fonts when `FontManager` is loaded;
   - Unit test dynamic button X-slot selection when 0, 1, or 2 neighbour buttons sit in the bank title bar.
2. Screenshots (made-up names only):
   - `BankViewsPanel` at `225 px` width in both `Normal bank` and `Value Tiers active` states (showing icon mode cards + live preview bars + folded `How it works`);
   - Open bank showing `GroupedBankRenderer` + non-overlapping title-bar button.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
```

---

### Brief 5 — Build Guard (`build-guard-plugin`)

```markdown
Name: Replace `BuildGuardPartyPanel` plain-text HTML dump with standard cards, skill/item icons, and headroom bars (`docs/overlay-standard.md`)
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/build-guard-plugin
Branch: main
Push-Policy: pr

## Dependencies
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)

## Fixes Required (`file:line` vs `origin/main` `ef84e92`)
1. **Replace `BuildGuardPartyPanel` Plain-Text HTML Dump (`BuildGuardPartyPanel.java:18-122`, `BuildGuardPlugin.java`):**
   - Delete `line()` and `heading()` `<body style='width:180px'>` HTML helpers (`:112-121`, which scale to `~234 px` and clip past the `225 px` sidebar).
   - Inject `SkillIconManager` and `ItemManager` into `BuildGuardPartyPanel` (passing immutable view snapshots from `BuildGuardPlugin` so zero client-thread calls run on the EDT).
2. **Build Standard Card Layout (`225 px` `PluginPanel`):**
   - **Local Build Summary Card (top, always useful even solo!):** `DARKER_GRAY_COLOR` `Card` with `3 px` accent stripe (`GOOD` when safe, `WARN` within 1 level/500 xp of cap, `DANGER` if breached), title `MY BUILD`, right badge naming preset/combat level, and one row per guarded skill (`[16px SkillIconManager icon] Defence 1/1` left, `No XP` / `Cap 45` right + `MeterBar` XP headroom for numeric caps).
   - **Party Status / Controls Card:** Header `PARTY` + right badge (`"3 members"` or `"Solo"`), concise status row when not in a party or sharing is off (1-2 line pixel-measured `Wrap`, never overflowing `185 px`).
   - **Party Member Cards (`FoldCard` per party member):** Painted `7 px` state dot + member name left, combat/build tag right; body shows `[16px SkillIconManager icon] Skill` / `level / cap` `KeyValueRow`s + headroom `MeterBar`s.
   - **Shared Holdings (`Who has what` — `:85-108`):** Replace comma-separated item prose with a `FoldCard` (`SHARED ITEMS` + count badge) containing `[24x22 ItemManager icon] Item name` left and holder count/member badge right (full per-member breakdown in hover tooltip or click-to-expand sub-rows).

## Hub & Config Invariants
- Keep `version=` (empty) and `build=standard` in `runelite-plugin.properties`; freeze existing `@ConfigGroup` and `keyName`s.
- Keep party sharing opt-in / explicit per Hub Rule R24 (never auto-join party on login).
- Run `python3 tools/tokens.py --check`, `./gradlew test`, and `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Headless Swing tests first:
   - Render `BuildGuardPartyPanel` at `225 px` width across `Not in party`, `Sharing off`, `Solo 1-Def Pure`, and `4-Member Party with 15 shared items`; assert every component fits within `<= 209 px` width, zero `<body style='width:` strings exist, and skill/item icon slots are populated.
2. Screenshots (made-up names only, e.g. `"Oak Pure"`, `"Granite Lark"`, `"Rune Wren"`):
   - Solo state and 3-member party state at `225 px` sidebar width.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
```

---

### Brief 6 — Return Sets (`return-sets-plugin`)

```markdown
Name: Migrate `ReturnSetsOverlay`, `GrandExchangeSetupOverlay`, `BankItemOverlay`, and `ReturnSetsPanel` (removing all emoji/Unicode tofu boxes) to `docs/overlay-standard.md`
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/return-sets-plugin
Branch: main
Push-Policy: pr

## Dependencies
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)

## Fixes Required (`file:line` vs `origin/main` `c42fa20`)
1. **`ReturnSetsOverlay` + `OverlayTheme` (`ReturnSetsOverlay.java:23-188`, `OverlayTheme.java:28-218`, `OverlayRow.java:22-364`):**
   - Replace legacy stone/gold `OverlayTheme` (`GROUND 16,14,11`, `EDGE 93,82,58`, underline `OverlayTheme.title`) with `OverlayStyle` (`22, 22, 26, 220` ground, `3 px` left accent stripe coloured `GOOD` when ready to return, `WARN` when ready to withdraw from bank, `DANGER` when GE shortfall exists; uppercase set name left; `"14/18"` readiness badge right).
   - Add a readiness `BarRow` (`Carried + Bank / Needed`) + `[16px ItemManager icon] Item` / `Withdraw N` or `Buy N` rows + `Rule` + `GE buy` / `~210k gp` key-value row. Delete all `OverlayRow.note(...)` prose sentences (`:108, 118, 169`).
2. **`GrandExchangeSetupOverlay` (`GrandExchangeSetupOverlay.java:35-417` — Fix Tofu-Box Unicode & Prose Pill):**
   - **Remove all Unicode `\u2714`, `\u2022`, and `\u00d7` characters** (`:210, 229, 236, 243, 248, 283, 289, 295, 299`) — they render missing-glyph boxes in `FontManager.getRunescapeBoldFont()`.
   - Restyle pill onto `OverlayStyle` tokens (`BACKGROUND = 22, 22, 26, 235`, `3 px` left accent bar in `GOOD` when `offerQty == needed`, `WARN` when over, `ACCENT` when entering; `VALUE_TEXT_ANTIALIAS_OFF`; `1 px` black shadow).
   - Keep pill text compact and ASCII-only (`"Need 425  ·  +100 x4"` or `"Target 425 ok"`), highlighting `targetButton` in `ACCENT`/`GOOD` instead of neon `0, 255, 128`.
3. **`BankItemOverlay` (`BankItemOverlay.java:32-298`) & `BankGearButtons` (`BankGearButtons.java:168-276`):**
   - In `BankItemOverlay.java:164-187`, set `KEY_TEXT_ANTIALIASING = VALUE_TEXT_ANTIALIAS_OFF`, add `1 px` `Color.BLACK` drop shadow behind withdraw quantity text (`:186`), and align slot/badge colours with `OverlayStyle` (`WARN` amber to withdraw, `GOOD` green matched slot, `DANGER` red wrong slot).
   - In `BankGearButtons.java:184, 226, 250`, add dynamic bank title-bar neighbour collision avoidance (`BankButtonSlots.pick` pattern) so buttons never overlap Quest Route, Quest Helper, or Bank Views.
4. **`ReturnSetsPanel` (`ReturnSetsPanel.java:59-2181` — Strip Every Emoji / ASCII Header & Card Sections):**
   - **Purge every emoji and non-ASCII symbol** across `ReturnSetsPanel.java`: `"🥋"` (`:365`), `"🎒"` (`:370`), `"✔"` (`:794`), `"📦"` (`:800, 862`), `"❌"` (`:806, 1483`), `"☠"` (`:841`), `"⚠"` (`:851`), `"🔒"`/`"🔓"` (`:1083, 1496`), `"•"` (`:834, 836`), and `"…"` (`:1454`). Replace with OSRS sprites (`778` equipment, `777` backpack), painted `10x10` padlock / dot icons, and `".."`.
   - Replace `[🥋 Equipment] [🎒 28-Slot Bag]` (`:360-381`) with standard `SegmentedTabs` (`2 px` `BRAND_ORANGE` active underline + optional `14x14` sprites `778`/`777`).
   - Replace `statusPanel` (`:311-349, 790-880` 6-line HTML prose dump) with an accent-striped Readiness `Card`: `3 px` semantic stripe (`GOOD` / `WARN` / `DANGER`), header `READY` / `WITHDRAW` / `SHORTFALL` + right `"14 / 18"`, readiness `MeterBar`, and aligned `KeyValueRow`s (`Carried`, `In bank`, `To buy`, `GE cost`, `1 death cost`, plus compact `Bank unseen` warning row when `!isBankSeen()`).
   - Replace `"--- Supply Quantities ---"` (`:536`) and `"--- Rune Pouch Runes ---"` (`:960`) with `FoldCard`s (`SUPPLIES`, `RUNE POUCH` + count badges, `[16px rune icon] Rune name` / `qty` rows).
   - Fix `createInventorySupplyRow` (`:1432-1572`): remove hardcoded `substring(0, 8) + "…"` truncation (`:1452-1455`) and emoji status text (`:1472-1484`), using pixel-fitted `BorderLayout` labels + semantic right-side `have/need` / `Buy N` tag + painted padlock toggle + `qtyField` within `<= 197 px`.
   - Fix `int` price truncation at `:834, 841` (pass `long` to `QuantityFormatter.quantityToRSDecimalStack` / `long`-safe compact formatter per Hub Rule R19).

## Hub & Config Invariants
- Keep `version=` (empty) and `build=standard` in `runelite-plugin.properties`; freeze `@ConfigGroup` and all existing config keys.
- Run `python3 tools/tokens.py --check`, `./gradlew test`, and `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Source + headless UI tests first:
   - Source/string scan test asserting **zero** surrogate-pair emoji or banned Unicode (`\u2714`, `\u274c`, `\u26a0`, `\u2620`, `\u2022`, `\u00d7`, `\u2026`, `U+1F000..U+1FFFF`) in `src/main/java`;
   - Headless `225 px` `ReturnSetsPanel` layout test across `Ready`, `Withdraw`, `Shortfall`, `Bank unseen`, and `Rune Pouch` states asserting `maxX <= 209`;
   - `GrandExchangeSetupOverlay` & `ReturnSetsOverlay` render tests verifying ASCII-only strings, `1 px` text shadow, and `VALUE_TEXT_ANTIALIAS_OFF`.
2. Screenshots (made-up set/account names only, e.g. `"F2P Pure Return"`, `"Med NH Hybrid"`):
   - `ReturnSetsOverlay` on light + dark terrain (`Ready`, `Withdraw`, `Shortfall`);
   - `GrandExchangeSetupOverlay` pill + highlighted `+100` button in GE;
   - `BankItemOverlay` bank withdraw badges + 28-slot ghost inventory;
   - `ReturnSetsPanel` (`Equipment` tab, `28-Slot Bag` tab, `Supplies` & `Rune Pouch` cards) at `225 px` width.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
```

---

### Brief 7 — Player Compare (`player-compare-plugin`)

```markdown
Name: Migrate `PlayerComparePanel` from Swing `JTabbedPane` and system fonts to `docs/overlay-standard.md` cards, OSRS fonts, icons, and bars
Project: RuneLite/
Repo: /Users/vincevasile/Documents/dev/runelite_plugins/10-plugins-owned/player-compare-plugin
Branch: main
Push-Policy: pr

## Dependencies
- Standard spec: `/Users/vincevasile/Documents/dev/runelite-plugin-dev/docs/overlay-standard.md`
- Shared UI kit: `task-8a8e23d2` (`RUNELITE-523`)

## Fixes Required (`file:line` vs `origin/main` `55d6c36`)
1. **Replace `JTabbedPane`, System Fonts, and Unicode Symbols (`PlayerComparePanel.java:49-901`):**
   - Replace `JTabbedPane` (`:124` `Compare` / `Board`) with `SegmentedTabs` (`2 px` `BRAND_ORANGE` active underline on `DARKER_GRAY_COLOR`).
   - Replace derived system fonts (`deriveFont(11f)` / `deriveFont(10f)` at `:60-65`) with `FontManager.getRunescapeSmallFont()` and `getRunescapeBoldFont()` (with headless test fallback).
   - Remove Greek `"Σ"` (`:77`) and Unicode `"…"` (`:562`); use `SpriteManager` Overall icon (or ASCII `"TTL"` fallback) and `".."`.
2. **Roster & Lookup Card (`PlayerComparePanel.java:90-260`):**
   - Wrap player lookup (`IconTextField`), endpoint selector (`Normal` / `Ironman` / `Seasonal`), and active roster in a `DARKER_GRAY_COLOR` `Card` with `3 px` accent stripe (`PLAYERS` left, `"N loaded"` right badge).
   - Replace raw `JScrollPane(JList)` (`:98`) with compact player rows inside the card: `[7px painted Palette dot] Player name` left, total level / status right, compact `"x"` remove button (preserving `YOU_ROW` subtle highlight for local player).
3. **Compare View — Skill Grid, Bosses, Clues & Activities (`PlayerComparePanel.java:360-640`):**
   - Keep the 3-column 24-tile skill grid inside a `Card` (`SKILLS` header), using `16x16` `SkillIconManager` icons + leader colour tint + click-to-inspect detail `Card` showing per-player `[7px dot] Name`, `Lv 92`, and an XP/level `MeterBar` relative to the leader (`99` or group max).
   - Wrap `Bosses`, `Clues`, and `Activities` in `FoldCard`s (`BOSSES`, `CLUES`, `ACTIVITIES` + active count badge), adding `ItemManager` / `SpriteManager` icons per boss/clue tier and per-player `MeterBar`s / aligned `KeyValueRow`s instead of plain text rows.
4. **Leaderboard (`Board`) View (`PlayerComparePanel.java:730-901`):**
   - Put metric picker + source buttons (`Friends` / `Clan` / `Refresh`) in a top `Card`, and render `renderBoard()` (`:833-900`) inside an accent-striped `Card` (`metric.label.toUpperCase()` left, `"N loaded · age"` right badge).
   - Upgrade `boardRow()` (`:882-900`) to show `#rank`, `[7px painted player dot] Name`, right-aligned compact score, and a subtle relative `MeterBar` track scaled against rank `#1` (with full exact score/rank in tooltip).

## Hub & Config Invariants
- Keep `version=` (empty) and `build=standard` in `runelite-plugin.properties`; preserve rate-limited user-initiated hiscore lookup behaviour (`HiscoreClient` / Jagex rule compliance).
- Run `python3 tools/tokens.py --check`, `./gradlew test`, and `scripts/preflight.sh`.

## Tests & Screenshots Required
1. Headless Swing tests first:
   - Render `PlayerComparePanel` at `225 px` width with 5 players (`12`-character OSRS names and `200M` XP / `10k` boss KC) on both `Compare` and `Board` views; assert zero `JTabbedPane` instances, zero `"Σ"`/`"…"` characters, and `maxX <= 209` on every child component.
2. Screenshots (made-up placeholder names only, e.g. `"Cedar Hawk"`, `"Cobalt Pike"`, `"Ashen Kite"`):
   - `Compare` view (roster card + 24-tile skill grid + expanded skill detail bar card + Bosses `FoldCard`) at `225 px` width;
   - `Board` leaderboard view at `225 px` width.

## Spec interview
- Q: Standard? A (Board 2026-11-20): every plugin uses this nice clean overlay (GIM Group box); no exceptions; plain text is not acceptable.
```
