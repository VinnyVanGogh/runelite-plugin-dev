# Module: panel

A sidebar `PluginPanel` + `NavigationButton` wired to a configurable
`sidebarPosition` setting (`@ConfigItem keyName = "sidebarPosition"`,
name `"Sidebar position"`).

## What it adds

- `<Prefix>Panel`: a minimal `PluginPanel` shell using RuneLite's dark scheme
  and OSRS font.
- `<Prefix>SidebarButton`: owns `NavigationButton` creation, registration,
  live priority updates on `ConfigChanged`, and teardown in `shutDown()`.
  Because `NavigationButton` is immutable, changing `sidebarPosition` removes
  the old button and adds a rebuilt one reusing the same `PluginPanel` on the
  Swing EDT.
- Config item `sidebarPosition` in the `display` section, defaulting to
  `<Prefix>SidebarButton.DEFAULT_PRIORITY` (`7`), `@Range(min = -99, max = 99)`.
- README settings row documenting `<configGroup>.sidebarPosition` so
  `tools/hub_ready.py` verifies the key.
- `<Prefix>SidebarButtonTest`: verifies default priority, `@ConfigGroup` key
  presence (without reflection), live rebuild on `ConfigChanged`, ignored
  unrelated keys, and post-shutdown safety.

## Per plugin

- Set `DEFAULT_PRIORITY` to the plugin's existing `NavigationButton` priority
  so existing users do not see their sidebar jump after an update.
- Place your 16x16 (or 48x48, auto-scaled) `icon.png` in
  `src/main/resources/<pkg>/icon.png`. `loadIcon` uses `getResourceAsStream`
  and falls back to a drawn placeholder until you add one.
- Keep `sidebarPosition` frozen once published.
