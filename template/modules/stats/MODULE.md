# Module: stats

`StatSnapshot` — every skill's real level, boosted level and experience, read
once and published immutably.

## The two things this module exists to get right

**Boosted versus real.** `getBoostedSkillLevel` is what the stats tab shows
right now, potion included. `getRealSkillLevel` is what the account is. Most
requirements check the real level; a few explicitly allow a boost. A plugin
that reads the wrong one tells a player they qualify for content they cannot
enter, which they find out by walking there.

**Do not carry your own experience table.** `net.runelite.api.Experience`
already has `getXpForLevel`, `getLevelForXp`, `MAX_REAL_LEVEL` and
`MAX_VIRT_LEVEL`. A second copy in your repo is a second copy to get wrong,
and `AGENTS.md` says the same thing about magic numbers generally: use the API
constants.

## Shape

Immutable snapshot, replaced wholesale on `StatChanged`, published through a
`volatile` field. Readers never see a half-updated set. This is the same
pattern the core plugin skeleton uses for its tick snapshot, for the same
reason.
