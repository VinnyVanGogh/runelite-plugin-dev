# Overlay / panel component kit

The code form of [`overlay-standard.md`](overlay-standard.md). Plugin Hub
plugins cannot share a runtime library, so the kit is **vendored source**:
`template/kit/` is the one source of truth, `scripts/kit-sync.sh` copies it into
each plugin under `<plugin package>.kit`, stamped with a version.

Every plugin carries it (the standard has no exceptions);
`scripts/new-plugin.sh` vendors it automatically.

## Components

Overlay (in-game, `Graphics2D`):

| Class | Role |
| --- | --- |
| `KitStyle` | tokens, fonts (OSRS, headless fallback), shadowed text, `fit()` with `..`, render hints |
| `Card` | header bar (3px accent stripe, uppercase title, right value) + rows; `.dimmed(true)` for idle |
| `CardOverlay` | `Overlay` base class: implement `card()`, return null to hide |
| `CardRows` | `line`, `row`, `sub`, `bar` (inline), `twoTierBar`, `rule`, `spacer`, `cells`, `tabs` |
| `Slot` | left slot of a row: `none()`, `dot(color)`, `icon(image, letter)` |
| `KitIcons` | `item(ItemManager, id)`, `skill(SkillIconManager, skill)`, cached scaling, badge fallback |

Sidebar (Swing, 225px `PluginPanel`): `Column`, `PanelCard` (optional fold),
`PanelRow`, `MeterBar`, `SegmentedTabs`, `PanelIconCell`.

## Adopting it in a plugin

New plugin: nothing to do, the scaffold vendors it. Existing plugin:

```
scripts/kit-sync.sh ~/Documents/dev/runelite_plugins/<group>/<plugin>
```

Then in the overlay (see `template/modules/overlay`):

```java
class MyOverlay extends CardOverlay
{
	@Override protected Card card()
	{
		Snapshot s = plugin.snapshot();          // published on the last tick
		if (s == null) return null;
		return new Card("Woodcutting", s.target, s.active ? KitStyle.GOOD : KitStyle.MUTED)
			.add(CardRows.row(Slot.icon(KitIcons.skill(skills, Skill.WOODCUTTING), "W"),
				"Rate", KitStyle.TEXT, s.rate, KitStyle.MUTED))
			.add(CardRows.bar(Slot.none(), "Lv " + s.level, s.pct + "%", s.fraction, KitStyle.GOOD))
			.dimmed(!s.active);
	}
}
```

`card()` runs every frame: read the snapshot, allocate nothing heavy, never call
the client. Fetch the `ItemManager` / `SkillIconManager` by injection in the
plugin, not the kit. Sidebar: build a `Column` of `PanelCard`s and add it to
your `PluginPanel`.

Never edit the vendored files. To change the kit, edit `template/kit/`, bump
`template/kit/VERSION`, add a `LESSONS.md` row if it came from review, and
re-sync plugins.

## Version marker and staleness check

- `KitVersion.VERSION` in the vendored sources, and `.rl-kit` in the plugin root
  (version + sha256 of each vendored file).
- `scripts/kit-sync.sh --check <plugin>`: `CURRENT`, `STALE` (older kit),
  `MODIFIED` (hand-edited), `MISSING`; exit 1 unless current.
- `scripts/kit-sync.sh --check-all [root]` sweeps every plugin under
  `~/Documents/dev/runelite_plugins` (`--strict` also fails plugins that have
  not adopted the kit).
- `scripts/preflight.sh` inside a plugin fails if `.rl-kit` is missing or a kit
  file was edited (it cannot see the template, so it cannot judge "latest").

## Screenshot tests

`template/kit/test/KitRenderTest.java` is vendored with the kit and runs in
every plugin's `./gradlew test`. It draws each component on a dark ground and on
a light desert ground, asserts pixels (accent stripe, card ground, MUTED/TEXT
contrast >= 4.5 on light terrain, bar fill and clamping, no antialiased text,
idle dimming, right value never truncated, icon cache hit, sidebar rows inside
209px, tab switching, ASCII-only sources) and writes PNGs to
`build/kit-screenshots/` for a person to look at.
