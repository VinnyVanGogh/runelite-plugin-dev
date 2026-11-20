# The manifest file

`plugins/<slug>` in `runelite/plugin-hub`, no extension.

```
repository=https://github.com/<owner>/<repo>.git
commit=<full 40-char hash>
authors=<optional display name>
```

Real example, on master:

```
repository=https://github.com/VinnyVanGogh/combat-vitals-plugin.git
commit=7e9eac9c07548875c4ae09b17f0813f072661cd8
```

## Things that bite

**The slug is the config group is the identity.** Pick one name and use it for
the directory, `settings.gradle`'s `rootProject.name`, the `@ConfigGroup`, and
this file. Diverging them works but makes every later conversation harder.

**Check the slug is free before writing anything.** The Hub index is the
authority:

```sh
VERSION=$(curl -s https://raw.githubusercontent.com/runelite/plugin-hub/master/runelite.version)
curl -s "https://api.runelite.net/runelite-$VERSION/pluginhub" \
  | python3 -c "import json,sys; d=json.load(sys.stdin); print(len(d), 'plugins'); print('<slug>' in d)"
```

Found the hard way: `questpath` is already taken — `ripperosa/questpath`, 1426
installs. A collision discovered at review is a rename after the config group
is frozen.

**The commit must be a full 40-character hash**, and it must be pushed and
reachable on a public repo before CI runs.

**Updating the plugin is a one-line change** to `commit=` in the same file, as
a new PR.

**A plugin that talks to a third-party server carries `warning=`** here, in
the Hub manifest (not `runelite-plugin.properties`), on top of the opt-in
`@ConfigItem` warning string. Drafted for GIM Utilities' Discord webhook
(`group-ironman-plugin/BRIEF.md:190-205`) and Quest Route
(`questpath-plugin/docs/hub-submission.md:11-13`):

```
warning=This plugin can post your own events to a Discord webhook you enter. This is optional, off by default, and sends your IP address to Discord, a 3rd party not controlled or verified by the RuneLite Developers.
```

Neither has been through review yet; record the reviewer's response in
`LESSONS.md` row 4 when one does. Counter-precedent: `shooting-stars-commands`
(`9b2fc0ad`) reaches a third-party API from an off-by-default toggle with the
config warning string and ships no manifest `warning=`; a plugin whose
network call is optional and off by default may not need one either.

## Reading the index for other purposes

That endpoint maps every live plugin slug to its install count. It is the only
reliable answer to "is my plugin actually installable yet", and it is also how
to find how widely used a plugin is before deciding to extend it rather than
write your own.
