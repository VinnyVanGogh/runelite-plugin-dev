# RuneLite Overlay & Sidebar Panel Standard

**Status:** Mandatory across all owned plugins (Board rulings 2026-11-20 & 2026-11-21)  
**Reference Implementation:** `group-ironman-plugin` (`OverlayStyle.java`, `GroupBoxOverlay.java`, `BoxIcons.java`, `BoxText.java`, `GroupIronmanPanel.java`, `ShopCards.java` at `origin/main` `d82619a`) and `combat-vitals-plugin` (`SplashOverlay.java` idle-dimming model at `origin/main` `d0672b4`)  
**Shared Component Kit Task:** `task-8a8e23d2` (`RUNELITE-523`) vendors the reusable primitives specified below into `template/modules/overlay/` and `template/modules/panel/`.

---

## 1. Core Mandate

Every owned RuneLite plugin must look and read like part of one cohesive suite modeled on GIM Utilities' **Group** box:

1. **One frame, one header, one row rhythm.** Every rectangular HUD card uses a dark neutral slate ground, a `3 px` left vertical accent stripe in the header, an uppercase bold title, and an optional right-aligned muted summary value. Never use stock RuneLite `OverlayPanel` brown/purple boxes (`ComponentConstants.STANDARD_BACKGROUND_COLOR`) or warm stone/gold gradient frames.
2. **Aligned rows, never wrapped prose.** Data is rendered in structured rows: `[optional state dot or game icon] [left label] [right-aligned value]`, with an optional indented muted sub-row where needed. Never dump multi-sentence paragraphs (`OverlayRow.note`, `WrapLabel`, or `<html><body style='width:...'>` walls) to report numbers, rates, requirements, or statuses.
3. **Progress bars instead of `"x to go"` sentences.** Any bounded progress toward a level, item count, timer, health pool, or cap is drawn as a progress bar with compact inline or header values (`Magic 55 · 76% · ~54m`), placing verbose breakdowns (`345 xp left · 42.1k xp/h · 118 casts`) in hover tooltips.
4. **Game icons wherever a game concept exists.** Items use `ItemManager`, skills use `SkillIconManager`, and game tabs/ranks/bosses use `SpriteManager` (scaled once and cached, with a crisp painted fallback badge while loading or when no sprite exists).
5. **ASCII + painted geometry only — zero Unicode symbols or emoji.** RuneLite's OSRS bitmap fonts (`getRunescapeSmallFont`, `getRunescapeFont`, `getRunescapeBoldFont`) do not contain glyphs for `▸`, `▾`, `→`, `↓`, `…`, `✔`, `❌`, `⚠`, `☠`, `🔒`, `🥋`, `🎒`, `📦`, `Σ`, `●`, or `○`; missing glyphs render as stray tofu boxes (`F`-like rectangles). Truncate with `".."`, paint carets/dots/locks with `Graphics2D`, and load real game sprites.
6. **Activity cards dim when stopped/idle and shine when active.** Live activity cards (skilling, splashing/casting, combat) render at full brightness (`1.0f` alpha, active accent) while actively performing the action, and dim (`0.55f` `AlphaComposite.SrcOver`, muted accent, concise status such as `"Not cutting"` or `"Idle · 16s"`) when stopped before hiding. Where replacing an established legacy activity badge (Combat & Skilling Vitals' skilling card), keep the legacy card behind `Card style = Clean / Retro` (default `Clean`).
7. **Sidebar panels obey the exact same visual standard.** Every `PluginPanel` (`225 px` wide) is built from `DARKER_GRAY_COLOR` cards, accent headers, painted fold arrows, aligned icon+label/right-value rows, `MeterBar` progress bars, and `ItemManager`/`SkillIconManager` grids — never raw plain-text HTML dumps, `JTabbedPane` chrome, or overflowing CSS widths.

---

## 2. Design Tokens

### 2.1 In-Game Overlay Colour Palette

All HUD card overlays must use these exact token values (derived from `group-ironman-plugin` `OverlayStyle.java:28-35`):

| Token | Value (`Color`) | Hex / RGBA | Role |
| --- | --- | --- | --- |
| `BACKGROUND` | `new Color(22, 22, 26, 220)` | `rgba(22, 22, 26, 0.86)` | Card ground. Neutral dark slate at `86%` alpha so bright desert, snow, or water tiles never wash out `MUTED` text. |
| `ACCENT` | `new Color(0xE0, 0xB0, 0x40)` | `#E0B040` | Default header stripe and header title colour (warm RuneLite gold). Shifts to semantic colour on state-driven cards. |
| `TEXT` | `new Color(0xEE, 0xEE, 0xEE)` | `#EEEEEE` | Primary left labels, actor/member names, item names (avoids harsh `#FFFFFF` bloom). |
| `MUTED` | `new Color(0x9A, 0x9A, 0xA2)` | `#9A9AA2` | Right-aligned secondary values, header badges (`"3 online"`), indented sub-rows, dimmed idle header stripe. |
| `DIM` | `new Color(0x80, 0x80, 0x88)` | `#808088` | Relative timestamps (`"2m"`, `"16s"`) drawn at `0.85f` font scale. |
| `GOOD` / `ONLINE` | `new Color(0x5C, 0xC8, 0x5C)` | `#5CC85C` | Active skilling/casting, online member dot, satisfied requirement, safe headroom. |
| `WARN` | `new Color(0xE8, 0xB1, 0x3F)` | `#E8B13F` | Partial stock/in-bank withdraw needed, low runes/timer/aggro warning, 1 level from cap. |
| `DANGER` | `new Color(0xE0, 0x5A, 0x50)` | `#E05A50` | Offline/critical HP, missing shortfall, blocked skill/quest, cap breached. |
| `RULE` | `new Color(255, 255, 255, 36)` | `rgba(255, 255, 255, 0.14)` | `1 px` horizontal divider separating logical groups inside a single card. |
| `BAR_TRACK` | `new Color(0, 0, 0, 140)` | `rgba(0, 0, 0, 0.55)` | Unfilled progress bar trough inside a card. |
| `BAR_BORDER` | `new Color(255, 255, 255, 28)` | `rgba(255, 255, 255, 0.11)` | Crisp `1 px` outline around standalone progress bars when needed. |

### 2.2 Sidebar (`PluginPanel`) Colour Palette

Sidebar panels sit next to RuneLite's native sidebars and map the overlay tokens onto `net.runelite.client.ui.ColorScheme`:

| Surface / Role | Value | Notes |
| --- | --- | --- |
| Panel outer ground | `ColorScheme.DARK_GRAY_COLOR` (`#282828`) | Outer `PluginPanel` background with `EmptyBorder(8, 8, 8, 8)`. |
| Card ground | `ColorScheme.DARKER_GRAY_COLOR` (`#1E1E1E`) | Every logical group lives inside a `6 px`-padded card with `6 px` bottom spacing. |
| Slot / inset cell | `new Color(0x3A, 0x3A, 0x3A)` (`#3A3A3A`) | Equipment, inventory, and icon-grid slot ground so empty slots visibly read against `#1E1E1E` (Board 2026-11-14). |
| Meter recessed track | `new Color(20, 20, 20)` (`#141414`) | `MeterBar` background track inside `#1E1E1E` cards. |
| Card accent / heading | `ColorScheme.BRAND_ORANGE` (`#DC8A00`) or `#E0B040` | `3 px` card accent stripe, active tab underline, painted fold chevron, uppercase section labels. |
| Primary / Muted / Semantic | `#EEEEEE`, `#9A9AA2`, `#5CC85C`, `#E8B13F`, `#E05A50` | Matches the in-game overlay tokens so status colours mean the exact same thing on both surfaces. |

### 2.3 Frame Geometry & Spacing

| Metric | In-Game Overlay Card | Sidebar `PluginPanel` |
| --- | --- | --- |
| Standard width | `220 px` (`BANNER_WIDTH = 250 px` for event toasts; `MIN_WIDTH = 140 px` for compact activity cards) | `PluginPanel.PANEL_WIDTH = 225 px` (`209 px` inside `8 px` panel border; **`197 px`** inside `6 px` card padding) |
| Outer padding | `8 px` left/right, `6 px` top/bottom (`new Rectangle(8, 6, 8, 6)`) | Panel: `EmptyBorder(8, 8, 8, 8)`; Card: `EmptyBorder(6, 6, 6, 6)` + `6 px` bottom margin |
| Row vertical gap | `3 px` (`new Point(0, 3)`) | `2–4 px` inside cards; `6 px` between cards |
| Header accent stripe | `3 px` wide × full header height (`fm.getHeight() + 2`), `5 px` gap to title | `3 px` left matte/painted stripe on primary/status cards; `8×8` painted `Arrow` (`4 px` gap) on foldable cards |
| Left/right text safety gap | `6 px` minimum (`GAP = 6`) | `4–6 px` horizontal gap (`BorderLayout(4, 0)` or `GridBagConstraints` `insets.right = 6`) |
| State dot slot | `7 px` circle (`1 px` black shadow at `+1,+1`) in `12 px` left slot | `7 px` painted circle (`JComponent` / `Icon`) with `4 px` gap |
| Inline row icon | `14–16 px` (`Math.max(8, fm.getHeight() - 2)`) + `3–4 px` gap | `16×16` (`SkillIconManager` small) or `24×22` / `36×32` (`ItemManager`) + `4 px` gap |

### 2.4 Typography, Antialiasing & ASCII-Only Invariants

1. **Fonts:** Always obtain fonts from `net.runelite.client.ui.FontManager`:
   - `FontManager.getRunescapeSmallFont()` — dense rows, secondary captions, bar labels, timestamps, sidebar controls.
   - `FontManager.getRunescapeFont()` — standard overlay rows when user selects normal/large text.
   - `FontManager.getRunescapeBoldFont()` — card headers, hero numbers.
   - *Headless test safety:* Wrap static font lookups in a helper catching `LinkageError | RuntimeException` and falling back to `new Font(Font.SANS_SERIF, ..., 12)` so unit tests run without initializing the full client font cache.
   - **Never** mix `FontManager.getDefaultFont()` / `getDefaultBoldFont()` or `getFont().deriveFont(11f)` with OSRS fonts in production panels.
2. **Rendering Hints (Critical):**
   ```java
   g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
   g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_OFF);
   ```
   Shape antialiasing stays **ON** so `7 px` state dots, orbs, and polygon chevrons have smooth edges. Text antialiasing stays **OFF** because OSRS fonts are pixel bitmaps — enabling `VALUE_TEXT_ANTIALIAS_ON` blurs them into muddy grey halos.
3. **1 px Black Drop Shadow:** Every string drawn on the game canvas must draw a `Color.BLACK` shadow at `(x + 1, baseline + 1)` (or via `OverlayUtil.renderTextLocation`). Never call bare `g.drawString` on an overlay without a shadow.
4. **Strict ASCII + Painted Shapes Rule:**
   - Truncation string is `".."` (two ASCII periods), never Unicode ellipsis `\u2026` (`…`).
   - Arrows, chevrons, ticks, crosses, locks, and status dots are either **ASCII** (`"->"`, `"x"`, `"+"`), **OSRS sprites** (`SpriteID` / `1217` / `1216`), or **painted `Graphics2D` geometry** (`fillPolygon`, `fillOval`, `drawLine`).
   - **Zero emoji or extended Unicode** (`🥋`, `🎒`, `✔`, `❌`, `⚠`, `☠`, `📦`, `🔒`, `🔓`, `▸`, `▾`, `↓`, `•`, `×`, `Σ`, `●`, `○`) anywhere in Java UI strings.

---

## 3. In-Game Overlay Component Specification

The shared overlay kit (`task-8a8e23d2`) provides declarative blocks rendered inside a framed `PanelComponent` (or direct `Graphics2D` card frame with identical pixel metrics). An overlay **declares its rows from a tick snapshot**; it never hand-rolls ad-hoc `drawRect`/`TitleComponent` math per plugin.

### 3.1 Card Anatomy

```text
┌──────────────────────────────────────────┐
│ █ GROUP                         3 online │  <- Header: 3px accent bar, UPPERCASE bold title, right muted badge
│ ──────────────────────────────────────── │  <- Rule (optional): 1px rgba(255,255,255,36) in 3px slot
│ ● Iron Maple                     Varrock │  <- Row: 7px dot, TEXT label, right-aligned MUTED value
│     Woodcutting (Yew)                    │  <- Sub-row (optional): 12px indent, MUTED/GOOD, 1 line max
│ ● Ember Fox                    graceful.. │  <- Truncate middle/detail with "..", NEVER right value
│ ──────────────────────────────────────── │
│ [icon] Iron Maple  Abyssal whip..     2m │  <- EventRow: 14px icon, actor, fitted detail.., 0.85x DIM time
│ [icon] Magic 55   ████████████░░░ 76% 9m │  <- BarRow: skill icon + progress bar (replaces "x to go" prose)
└──────────────────────────────────────────┘
```

### 3.2 Standard Overlay Primitives

1. **`Header(String title, String rightBadge, Color accent)`**
   - Draws `3 px` wide × `(boldFm.getHeight() + 2)` tall vertical bar in `accent` at `(x, y)`.
   - Draws `title.toUpperCase(Locale.ROOT)` in `boldFont` + `accent` at `x + 8`, fitted with `".."` so at least `6 px` separates it from `rightBadge`.
   - Draws `rightBadge` (e.g. `"3 online"`, `"Lv 15"`, `"2 / 5"`, `"Not cutting"`) right-aligned at `x + width - badgeW` in plain font + `MUTED` (or semantic colour when warning).
   - **Never** draw a full-width gold/brown underline under the title, and **never** centre the title like stock `TitleComponent`.

2. **`Row(IconOrDot leftSlot, String label, Color labelColor, String rightValue, Color rightColor)`**
   - Single-line (`maxLines = 1`) by default.
   - Left slot is one of:
     - `none` (`0 px`),
     - `dot(Color)` (`7 px` circle with `1 px` black shadow in a `12 px` slot), or
     - `icon(IconSpec)` (`14–16 px` cached game icon in an `iconSize + 4 px` slot).
   - `rightValue` is measured first and drawn flush right (`x + width - rightW`) — **never truncated** (a truncated number lies).
   - `label` gets the remaining width `width - leftSlot - (rightW > 0 ? rightW + 6 : 0)` and truncates with `".."`.
   - Optional `.indent(12)` creates a compact secondary line underneath an actor/stop row when a second datum genuinely belongs below (e.g. current activity under a member name), still capped to **1 line**.

3. **`EventRow(IconSpec icon, String actor, Color actorColor, String detail, String ago)`**
   - `[14px icon] [actor] [detail..] [0.85x DIM ago]`.
   - Protects `icon`, `actor`, and `ago`; `detail` gets `detailRoom = width - iconSlot - actorW - 4 - (agoW > 0 ? agoW + 6 : 0)` and fits with `".."`.

4. **`BarRow` (Progress Bar — Replaces All `"x to go"` Prose)**
   - Two layout modes depending on card density:
     - **Inline Compact Bar (`14 px` height):** Full-width `BAR_TRACK` trough, clamped `0..1` fill in semantic/skill colour (at ~`170` alpha so overlaid shadowed white text stays high-contrast), with left text (`[optional 12–14px icon] Magic 55`) and right text (`76% · ~54m`) drawn directly inside the bar.
     - **Two-Tier Bar (`smallFontHeight + 7 px`):** `keyValue` line (`Magic 54 -> 55` left in `TEXT`, `76% · ~54m` right in `MUTED`) over a `6 px` filled bar (`BAR_TRACK` + `1 px` `BAR_BORDER` + clamped fill).
   - Hovering the overlay/row (where mouse bounds are tracked via `TooltipManager`) shows exact figures (`345 xp remaining · 42,100 xp/h · ~54m`).

5. **`Rule()`**
   - `1 px` horizontal fill in `RULE` (`rgba(255, 255, 255, 36)`) centred inside a `3 px` vertical slot. Used to separate sections inside **one** card rather than spawning multiple detached boxes.

6. **`IconCache` / `BoxIcons`**
   - Resolves `ItemManager.getImage(itemId, qty, stack)`, `SkillIconManager.getSkillImage(skill, true)`, or `SpriteManager.getSpriteAsync(...)`.
   - **Performance invariant:** Scaling (`ImageUtil.resizeImage`) must be cached in a bounded `IdentityHashMap<BufferedImage, BufferedImage>` (or `(image, size)` cache) so `render(Graphics2D)` never allocates a new `BufferedImage` per frame. While an `AsyncBufferedImage` is still `0×0` / loading, or for non-sprite concepts, draw a crisp `size × size` rounded badge with a `1 px` outline and bold 1-letter glyph (`BoxIcons.badge`).

7. **Empty / Setup States (One Exception for Short Guidance)**
   - When an overlay is enabled before the player has configured a group/route/set, render the standard `Header` + **at most 2 short lines** (`<= 8 words` each, e.g. `Row("No active set", MUTED)` + `Row("Select one in sidebar", MUTED)`). Ensure `maxLines` never clips a required setup token or action word (cf. `task-a111c0f7`).

---

## 4. Activity Card Pattern (Active vs Dimmed Idle + Clean/Retro)

Per the Board's 2026-11-21 ruling, Combat & Skilling Vitals' `SplashOverlay` dimming behaviour (`SplashOverlay.java:111-127`) combined with the GIM `Group` box row grid is the **standard pattern for all live activity cards** (skilling, splashing/casting, combat/boss timers, active trips):

### 4.1 Visual States

| State | Trigger | Card Composite | Header Accent & Badge | Body Rows |
| --- | --- | --- | --- | --- |
| **Active (Bright)** | Player is actively performing the action (cutting, fishing, mining, casting, in combat). | `1.0f` (opaque standard `BACKGROUND`) | Bright semantic or skill colour (`GOOD #5CC85C`, skill colour, or `WARN`/`DANGER` if runes/HP/bag need attention). Right badge names target/mode (`"Yew"`, `"Splashing"`). | Clean `[icon] Label` / `Right value` rows + compact goal `BarRow`. Zero prose or `\|`-joined columns. |
| **Stopped / Idle (Dimmed)** | Action stopped (tree felled, rock depleted, spot moved, stopped casting) while within the linger window before auto-hide. | `AlphaComposite.SrcOver.derive(0.55f)` applied across the entire card (`try/finally` restoring original `Composite`). | Accent switches to `MUTED` (`#9A9AA2`) unless an active alert (`DANGER`/`WARN`) is firing. Right badge shows concise stopped state (`"Not cutting"`, `"Not fishing"`, `"Idle · 16s"`). | Same rows stay in place (dimmed by the card composite) so the player can still read XP/h, catch count, and goal bar without layout jitter. |
| **Expired / Hidden** | Linger timeout elapses with no new action. | Not drawn (`return null`). | — | — |

### 4.2 `Card style = Clean / Retro` Config Rule

- **Existing plugins migrating a shipped dense badge** (specifically `combat-vitals-plugin`'s skilling card `SkillingBadgeOverlay` / `SkillingBadgeRenderer`):
  - Add a config enum `Card style` with values `CLEAN` (`"Clean"`, **default**) and `RETRO` (`"Retro"`).
  - `CLEAN` renders the standard `OverlayStyle` Activity Card above (left accent stripe, skill/item icons, aligned label/value rows, inline goal bar, `0.55f` dimmed when stopped e.g. `"Not cutting"`).
  - `RETRO` preserves the legacy stacked full-bleed ribbon renderer untouched for players who prefer the classic compact ribbons.
  - Append the new `@ConfigItem` at the end of its section with a fresh `keyName` — never rename existing config keys.
- **New overlays and all other plugins:** Implement `Clean` only.

---

## 5. World, Scene & Interface-Slot Overlays

Overlays that annotate world geometry or game interface slots (`WidgetItemOverlay`, bank/shop/GE slot highlights, actor overhead bars, screen-edge pillars, NPC hulls, ground item labels) do **not** wrap a `220 px` panel around tiles, but they **must** obey the suite's rendering rules:

1. **Tokens:** Default highlight/status colours use `GOOD` (`#5CC85C`), `WARN` (`#E8B13F`), `DANGER` (`#E05A50`), or user-configured `Color` keys — never clashing neon cyan/magenta defaults.
2. **Fonts & Shadows:** Use `FontManager.getRunescapeSmallFont()` (or `getRunescapeBoldFont()` for primary callouts) with `KEY_TEXT_ANTIALIASING = VALUE_TEXT_ANTIALIAS_OFF` and a `1 px` `Color.BLACK` shadow (`x + 1, y + 1`).
3. **Slot Count Placement:** Never draw a plugin count directly on top of the bank/inventory's top-left yellow stack number; place shortfall/withdraw counts either above the slot (`BankNeedsOverlay` pattern) or in a `rgba(22, 22, 26, 230)` pill in the bottom-right / top-right corner with a `1 px` shadowed font.
4. **In-Interface Pills (e.g. GE Offer Setup):** Keep badge text compact (`"Need 91"` or `"80 more (11/91)"`), **ASCII-only** (never `\u2714`, `\u2022`, `\u00d7`), and move button-click instructions (`"Click [...] or +10 x8"`) to a hover `Tooltip` or a short secondary tag.
5. **Native Interface Buttons (Bank & GE Title Bars):** Use native OSRS button sprites (`195` unpressed, `196` pressed) with a `3 px`-inset icon sprite/item, and scan existing dynamic children on the title-bar row (`BankButtonSlots.pick` pattern) so buttons from Quest Helper, Quest Route, Bank Views, and Return Sets never stack on top of each other when co-loaded.

---

## 6. Sidebar Panel Standard (`PluginPanel` — `225 px` Budget)

### 6.1 The `225 px` Width Budget & The Swing HTML CSS Trap

RuneLite's `PluginPanel.PANEL_WIDTH` is **`225 px`**. With `EmptyBorder(8, 8, 8, 8)` on the panel (`-16 px`) and `EmptyBorder(6, 6, 6, 6)` on a card (`-12 px`), a card's interior is **`197 px`** wide (and ~`189 px` when a scrollbar appears).

> **CRITICAL BAN — Never write `<html><body style='width:175px'>` or `width:180px`:**  
> Swing's `BasicHTML` CSS engine (`CSS.LengthUnit`) multiplies `px` units by **`1.3`** (`96 / 72` dpi). A `JLabel` with `<body style='width:175px'>` requests **`~227 px`** of screen width — wider than the entire `225 px` sidebar — clipping the right edge of every line inside a card (`ShopCards.java:27-31`).
> - **For data:** Never use HTML wrapping at all. Use aligned Swing row layouts (`KeyValueRow`, `MeterBar`, `ItemGrid`).
> - **For 1–2 line empty-state or setup hints:** Measure pixel width directly via `BasicHTML.createHTMLView(label, html)` + `view.setSize(maxPixels, Float.MAX_VALUE)` (`ShopCards.Wrap` / `WrapLabel`, using `maxPixels <= 185` inside cards and `<= 197` outside cards).

### 6.2 Required Sidebar Building Blocks (Shared Panel Kit)

1. **`Column`**
   - `JPanel` with `BoxLayout.Y_AXIS` whose `addImpl` forces `setAlignmentX(Component.LEFT_ALIGNMENT)` on every `JComponent` (preventing Swing's mixed `0.0f` `JLabel` vs `0.5f` `JPanel` alignment bug that shifts rows past the right edge).

2. **`Card` and `FoldCard`**
   - `DARKER_GRAY_COLOR` (`#1E1E1E`) background, `6 px` inner padding, `6 px` bottom gap, `getMaximumSize()` capped to `(Integer.MAX_VALUE, getPreferredSize().height)`.
   - **Header row:** Optional `3 px` left accent stripe (`BRAND_ORANGE` / `#E0B040` or semantic state colour), bold title (`getRunescapeBoldFont()`), and right-aligned muted summary/count (`"3 / 7"`, `"Paused"`, `"Active"`).
   - **`FoldCard`:** Adds a painted `8×8` `Polygon` chevron (`Arrow`, pointing right when folded, down when open — never `"+ "`/`"- "` or Unicode `▸`/`▾`) and optional collapsed `18×16` item-icon preview strip (`ShopCards.header` pattern). Fold state is pure UI state (or per-character `RSProfile` convenience), never rewriting plugin config on open/close.

3. **`SegmentedTabs` (Replaces `JTabbedPane`)**
   - Compact `GridLayout` toggle strip (`Segment` buttons with `DARKER_GRAY_COLOR` fill + `2 px` `BRAND_ORANGE` bottom active bar, or `MaterialTabGroup` with `20×20` async `SpriteManager` icons + text fallback).
   - **Heavyweight canvas performance rule:** Switch tab bodies via `CardLayout` (`setVisible`), and hide showing containers (`setVisible(false)`) across `removeAll()` rebuilds (`QuestpathPanel.clearBodies` pattern) so AWT's heavyweight/lightweight mixing pass runs once instead of `O(N)` per child over the game canvas. Never use Swing's default `JTabbedPane`.

4. **`KeyValueRow`**
   - `BorderLayout(4, 0)` (or 2-column `GridBagLayout`):
     - `WEST`: optional `16×16` skill icon, `24×22` item icon, or `7 px` painted colour dot;
     - `CENTER`: primary `JLabel` in `#EEEEEE` with `setMinimumSize(new Dimension(0, rowHeight))` so Swing truncates long names cleanly instead of pushing `EAST` off the right edge;
     - `EAST`: right-aligned value `JLabel` in `#9A9AA2` or semantic colour (`GOOD`/`WARN`/`DANGER`), never truncated.
   - Full untruncated label and breakdown attach via `setToolTipText(...)` (`null` when empty, never `""` which renders a blank tooltip balloon).

5. **`MeterBar`**
   - `6–14 px` tall custom `JComponent` (`#141414` recessed track, clamped `0..1` semantic fill, optional shadowed inline `getRunescapeSmallFont()` label + right percentage/ETA). Used for XP goals, combat level progress, bank/regear readiness, boss rank share, and skill cap headroom.

6. **`ItemGrid`, `EquipmentPaperDoll` & `SkillGrid`**
   - **5-col Bank/Storage Grid:** `36×32` `AsyncBufferedImage` cells (`GridLayout(0, 5, 2, 2)` = `188 px`, fits cleanly inside `197 px` card).
   - **Compact `SmallItem` Grid (4-col bag / 3-col worn):** `22×20` or `28×28` cells on `#3A3A3A` slot ground, with OSRS equipment slot silhouettes on empty worn slots and shadowed yellow stack counts.
   - **3-col Skill Grid:** `GridLayout(0, 3, 2, 2)` with `16×16` `SkillIconManager` icons + level text + exact XP tooltip.

7. **Persistent Inputs & Live Activity Card Persistence**
   - Search fields (`IconTextField`), dropdowns, and spinners that users type into must be constructed once and kept outside tick-rebuild containers (or guarded by `editFocusTracker` + signature gates) so XP drops and inventory events never steal focus or wipe half-typed text.
   - Live activity cards in sidebars (e.g. Combat & Skilling Vitals' `Live` tab) **never collapse to `"Not skilling"` the moment an animation stops**: they remain visible in a dimmed `Paused` state showing active and paused durations until the user clicks `Reset session` / `Clear` on the right-click menu.

---

## 7. Threading, Performance & Hub Compliance Invariants

1. **Snapshot on Client Thread, Pure Render on EDT / Canvas:** Build immutable `volatile` snapshots on `GameTick` / event subscribers on the client thread. Never call `client.*` on the Swing EDT, and never allocate scaled images, sort lists, or scan widgets/scenes per frame inside `Overlay.render(Graphics2D)` (excluding lightweight interface-open bounds reads).
2. **Coalesced Sidebar Redraws:** Gate sidebar rebuilds behind content signatures and coalesce bursts (`RedrawCoalescer` / `SwingUtilities.invokeLater` single-flight flag) so rapid `StatChanged` / `ItemContainerChanged` events do not stall the EDT.
3. **Token Budget Awareness:** Reusing the shared kit (`OverlayStyle`, `PanelStyle`, `KeyValueRow`, `MeterBar`, `FoldCard`) instead of bespoke inner classes per tab keeps every plugin comfortably below the Plugin Hub's `200,000`-token `reviewbot` limit (`python3 tools/tokens.py --check`).

---

## 8. Concrete Do / Don't Examples

### Example 1 — XP / Level Goal Readout (Sidebar & Overlay)

**DON'T (Prose wall & `"x to go"` sentence — Board 11-20 screenshot offender in `LiveSection.java`):**
```text
Goal Magic level 55: 345 xp to go (100%), no rate yet (session), ~54m at 380 xp/hr (active)
Session: 1,240 xp (42.1k/hr) | Hour: 8,900 xp | Day: 44,200 xp
```

**DO (Skill icon + inline `MeterBar` + aligned `KeyValueRow`s; exact breakdown in tooltip):**
```text
┌─────────────────────────────────────┐
│ █ MAGIC                      Active │
│ [magic] 54 -> 55  ███████████░  99% │  <- MeterBar (tooltip: "345 xp left · ~54m at 380/h")
│ Session           +1.2k  ·  42.1k/h │
│ Today                        +44.2k │
└─────────────────────────────────────┘
```

---

### Example 2 — Combat Target Readout (`CombatVitalsPanelOverlay`)

**DON'T (Stock RuneLite `OverlayPanel` purple/brown box — Board 11-20 screenshot offender):**
```text
┌───────────────────┐
│     Forester      │  <- Centred TitleComponent on brown/purple translucent box
│       8/17        │  <- Plain text fraction, no bar, no level, no stats
│ Your Atk    +42   │
│ Their Def   +12   │
└───────────────────┘
```

**DO (Standard `OverlayStyle` card with `3 px` accent stripe, HP `BarRow`, and icon stat grid):**
```text
┌─────────────────────────────────────┐
│ █ FORESTER                    Lv 15 │  <- 3px DANGER/ACCENT bar, uppercase title, right level
│ HP                ████████░░░░ 8/17 │  <- BarRow with exact/approx HP
│ ─────────────────────────────────── │
│ [atk] +42   [str] +38   [def] +12   │  <- Compact icon-labelled stat cells (no prose)
│ [mag]  +0   [rng]  +0   [max]   9   │
└─────────────────────────────────────┘
```

---

### Example 3 — Skilling Activity Card: Active vs Dimmed Idle (`Clean` Default, `Retro` Option)

**DON'T (Stacked centred ribbons with pipe-separated columns & no idle dimming):**
```text
┌──────────────────────────────────────┐
│           Woodcutting (74)           │
│     24 caught in 3m | 42.5k xp/h     │
│   75 Woodcutting: 18,420 xp (41m)    │
└──────────────────────────────────────┘
```

**DO — Active (`1.0f` alpha, bright `GOOD` `#5CC85C` accent stripe):**
```text
┌─────────────────────────────────────┐
│ █ WOODCUTTING                   Yew │  <- 1.0f alpha, #5CC85C accent bar
│ [wc]  Rate                  42.5k/h │
│ [log] Cut            24  ·  Bag 9/28│
│ Lv 75             ████████░░░   68% │  <- Inline/two-tier BarRow (tooltip: 18.4k xp · ~26m)
└─────────────────────────────────────┘
```

**DO — Stopped / Idle (`0.55f` `AlphaComposite.SrcOver`, `MUTED` `#9A9AA2` accent stripe):**
```text
┌─────────────────────────────────────┐
│ ▒ WOODCUTTING           Not cutting │  <- Entire card drawn at 0.55f alpha; MUTED accent
│ [wc]  Rate                  42.5k/h │
│ [log] Cut            24  ·  Bag 9/28│
│ Lv 75             ████████░░░   68% │  <- Same rows, zero layout jump, zero prose
└─────────────────────────────────────┘
```

---

### Example 4 — GIM Compare Tab: Banked XP & Item Compare (`CompareTab.java`)

**DON'T (Plain-text `<html>` lines with `width:175px` CSS overflow — Board 11-20 screenshot offender):**
```text
Herblore: 54 -> 57 (+41.2k xp) — Ranarr weed x48, Avantoe x31, Irit leaf x90
Dragon scimitar:
Ember Fox: can use it now, +12 over Rune scimitar
Iron Maple: 3 levels short (Attack 57/60)
```

**DO (Cards, `SkillIconManager`/`ItemManager` icons, `MeterBar`, and member colour dots):**
```text
┌─────────────────────────────────────┐
│ ▾ [herb] HERBLORE          54 -> 57 │  <- FoldCard with skill icon & target level
│ ██████████████░░░░░░░  +41.2k xp    │  <- MeterBar toward Lv 57
│   [ranarr] Ranarr weed x48   +14.6k │  <- Expanded ItemManager source rows
│   [avantoe] Avantoe x31       +9.3k │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ █ [d-scim] DRAGON SCIMITAR     Slot │  <- Item card header with 36x32 icon & slot badge
│ ● Ember Fox        +12 vs Rune scim │  <- GOOD green right value
│ ● Iron Maple            Need 60 Atk │  <- WARN amber right value
│ ● Moss Owl              Owned / BiS │  <- MUTED grey right value
└─────────────────────────────────────┘
```

---

### Example 5 — Sidebar Headers & Controls (`ReturnSetsPanel` / `BuildGuardPartyPanel`)

**DON'T (Emoji tofu boxes, ASCII `---` dividers, and `width:180px` HTML dumps):**
```text
[🥋 Equipment] [🎒 28-Slot Bag]
❌ REGEAR SHORTFALL
Missing 4 items (need to buy on GE)
☠ 1 Death Cost: ~145k gp
--- Supply Quantities ---
[icon] Super res…  ❌ Buy:4  [🔒] [ 4 ]
```

**DO (Clean `SegmentedTabs`, accent-striped Readiness Card + `MeterBar`, painted lock icon):**
```text
[ Equipment ] [ 28-Slot Bag ]            <- SegmentedTabs (sprite/text, 2px orange active bar)
┌─────────────────────────────────────┐
│ █ SHORTFALL              14 / 18 ok │  <- 3px DANGER stripe, right count
│ ██████████████░░░░░░   Buy 4 items  │  <- MeterBar (carried + bank vs total)
│ Carried / Bank             6  /   8 │
│ Est. GE buy                 ~210k gp│
│ 1 death cost                ~145k gp│
└─────────────────────────────────────┘
┌─────────────────────────────────────┐
│ ▾ SUPPLIES                        6 │  <- FoldCard with painted Arrow, no "---" ASCII
│ [brew] Super restore(4)       Buy 4 │  <- Pixel-fitted label, painted lock icon + qty box
└─────────────────────────────────────┘
```
