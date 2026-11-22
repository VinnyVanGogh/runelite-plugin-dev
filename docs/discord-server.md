# Discord server: VinnyVanGogh RuneLite Plugins

Public invite: https://discord.gg/5kGk7aRDN8 (#bug-reports).

Set up by `scripts/discord-setup/discord_setup.py` through the
"VinnyVanGogh Plugins Bot". It is idempotent: it creates only what is missing and
never deletes or edits existing channels, roles or messages.

## Run it

The bot token is `DISCORD_PLUGINS_BOT_TOKEN` (StayPoint env, scope `org:RuneLite`).
Never print, log or commit it.

```
scripts/discord-setup/discord_setup.py --dry-run
scripts/discord-setup/discord_setup.py --write-docs docs/discord-server.md
```

`--write-docs` overwrites this file with the real channel and role ids.

The launch announcement is not part of setup. After the Board approves the text:

```
scripts/discord-setup/discord_setup.py post-announcement announcement.md
```

## Layout

| Category | Channels |
|---|---|
| INFO | #welcome, #announcements, #rules (all three read-only for @everyone) |
| SUPPORT | #bug-reports (existing, moved here), #suggestions, #help |
| PLUGINS | #gim-utilities, #quest-route, #combat-and-skilling-vitals, #player-compare, #bank-views, #return-sets, #build-guard |
| GENERAL | #general, #screenshots |

Roles: Moderator, Tester, and one per plugin (GIM Utilities, Quest Route,
Combat and Skilling Vitals, Player Compare, Bank Views, Return Sets, Build Guard).

## Ids

Not yet generated: the live run needs the bot token, which was not available in
the session that wrote the script. Run with `--write-docs` to fill this in.

## Tests

```
PYTHONPATH=scripts/discord-setup python3 -m unittest discover -s scripts/discord-setup -p 'test_*.py'
```
