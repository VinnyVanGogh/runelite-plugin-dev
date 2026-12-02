# Icon vote

Scripts for running plugin icon votes in Discord: build the option images, post one poll per plugin through a webhook, and tally the results.

## Where things live

| Variable | Default | What it holds |
| --- | --- | --- |
| `ICON_SRC` | `~/Documents/dev/plugin-icons-src` | Generated icons: round 1 `exec-*.png`, round 2 `round2/<plugin>/<n>.png` |
| `ICON_VOTE_DATA` | `~/Documents/dev/plugin-icons-src/vote` | Built options (`opts/`), sheets, `counts.json`, `round1-manifest.json`, `sent.json` |
| `PYTHON` | `python3` | A Python with Pillow installed |
| `POLLS_WEBHOOK` | none | The Discord webhook URL. Set it in your shell; the scripts never print it. |

The data folder is not committed.

## Scripts

1. `build_page.py` gathers every option per plugin (round-1 picks plus round 2), numbers them, writes full-size and 16px copies to `opts/`, a static `index.html`, and `counts.json`. Edit `KEEP` to choose which round-1 options stay.
2. `build_sheets.py` makes one image per plugin (`sheets/<plugin>.png`): each option at 128px with its 16px and 32px sidebar previews.
3. `send_polls.sh [--only "Plugin Name"] [--dry-run]` posts each plugin's sheet and then its poll (7 days, one pick; plugins with more than 10 options are split). It saves each poll's message id to `sent.json`.
4. `tally_polls.sh [message-id ...]` reads each poll back through the webhook and prints the votes per icon, the leader, and whether it has closed. With no ids it uses `sent.json`. A webhook can only read messages it posted itself.

## Typical run

```bash
python3 build_page.py && python3 build_sheets.py
./send_polls.sh --only "Bank Views" --dry-run
./send_polls.sh --only "Bank Views"
./tally_polls.sh
```
