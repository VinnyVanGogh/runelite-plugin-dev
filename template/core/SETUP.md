# __DISPLAY_NAME__: setup and development

The README is for players and stays short. Everything else lives here.

## Building

```sh
./gradlew build         # compiles and runs the tests, including HubRulesTest
./gradlew run           # launches a developer client with the plugin side-loaded
python3 tools/tokens.py # Plugin Hub token count (automatic review skips > 200k)
scripts/preflight.sh    # mechanical Plugin Hub checks before a PR
```

Logging in to the developer client uses a Jagex account:
<https://github.com/runelite/runelite/wiki/Using-Jagex-Accounts>

## Files on disk

The plugin keeps its files in its own data directory through RuneLite's
Filepath API (see `AGENTS.md`, File I/O). Nothing is written anywhere else.

## Screenshots

README images live in `docs/images/`. Use placeholder account names
(`GIM1`, `Member 1`), never a real player's name.

**Before every Hub submission or update**, update this file and the README for
the version being submitted, retake the screenshots (one per panel tab at
`docs/images/<tab-slug>.png`, plus each overlay state), then run:

```sh
python3 tools/hub_ready.py .
```

It must exit 0. It fails on a screenshot older than the last panel/overlay
change, a README config key that does not exist, or a panel tab with no image.
