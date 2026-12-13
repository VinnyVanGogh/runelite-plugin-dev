# Module: panel

A sidebar `PluginPanel` + `NavigationButton` with one fixed default priority.

There is deliberately **no** `sidebarPosition` / "Sidebar position" setting.
RuneLite already lets the user drag sidebar buttons and saves that order in the
active profile (`runelite.sidebarOrder`, `runelite.sidebarSide`); a per-plugin
position setting only fights it. `HubRulesTest` and `scripts/preflight.sh`
fail if a plugin declares `keyName = "sidebarPosition"`.

## What it adds

- `<Prefix>Panel`: a minimal `PluginPanel` shell using RuneLite's dark scheme
  and OSRS font.
- `<Prefix>SidebarButton`: owns `NavigationButton` creation, registration and
  teardown in `shutDown()`, using `DEFAULT_PRIORITY` (`7`).
- `<Prefix>SidebarButtonTest`: verifies the fixed priority, that no
  `sidebarPosition` config item exists, removal, and the icon fallback.

No config item and no README settings row are added.

## Per plugin

- Set `DEFAULT_PRIORITY` to the plugin's existing `NavigationButton` priority
  if it already shipped one.
- Place your 16x16 (or 48x48, auto-scaled) `icon.png` in
  `src/main/resources/<pkg>/icon.png`. `loadIcon` uses `getResourceAsStream`
  and falls back to a drawn placeholder until you add one.
- Never add a sidebar-position setting; the user's drag order is the control.
