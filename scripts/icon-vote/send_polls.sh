#!/bin/zsh
# Posts each plugin's icon sheet, then its poll, through $POLLS_WEBHOOK (never printed).
# Usage: send_polls.sh [--only "Plugin Name"] [--dry-run]
set -e
export GH_PAGER=cat GIT_PAGER=cat PAGER=cat
DIR="${ICON_VOTE_DATA:-$HOME/Documents/dev/plugin-icons-src/vote}"
ONLY=""; DRY=""
while [ $# -gt 0 ]; do
  case $1 in --only) ONLY=$2; shift 2;; --dry-run) DRY=1; shift;; *) echo "unknown arg $1"; exit 1;; esac
done
[ -n "$DRY" ] || [ -n "$POLLS_WEBHOOK" ] || { echo "POLLS_WEBHOOK is not set in this shell"; exit 1; }
PY="${PYTHON:-python3}"
OUT=$(mktemp -d)
$PY -I - "$DIR" "$ONLY" "$OUT" <<'EOF'
import json, sys
d, only, out = sys.argv[1:4]
counts = json.load(open(f"{d}/counts.json"))
if only and only not in counts:
    sys.exit(f"no plugin named {only!r}; options: {', '.join(counts)}")
slug = lambda s: "".join(c if c.isalnum() else "-" for c in s.lower()).strip("-").replace("--", "-")
k = 0
for name, n in counts.items():
    if only and name != only:
        continue
    k += 1
    json.dump({"sheet": f"{d}/sheets/{slug(name)}.png",
               "payload": {"content": f"**{name}**: which icon should it use? Small previews show RuneLite sidebar size."}},
              open(f"{out}/{k:02d}a.json", "w"))
    for lo in range(1, n + 1, 10):
        hi = min(lo + 9, n)
        part = "" if n <= 10 else f" (icons {lo}-{hi})"
        json.dump({"payload": {"poll": {"question": {"text": f"{name}: which icon?{part}"[:300]},
                   "answers": [{"poll_media": {"text": f"Icon {i}"}} for i in range(lo, hi + 1)],
                   "duration": 168, "allow_multiselect": False}}},
                  open(f"{out}/{k:02d}b{lo:02d}.json", "w"))
print(f"{k} plugin(s) ready")
EOF
for f in $OUT/*.json; do
  payload=$($PY -I -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1]))["payload"]))' $f)
  sheet=$($PY -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("sheet",""))' $f)
  if [ -n "$DRY" ]; then echo "${sheet:+[image $sheet] }$payload"; continue; fi
  if [ -n "$sheet" ]; then
    code=$(curl -s -o "$OUT/resp" -w '%{http_code}' --form-string "payload_json=$payload" -F "files[0]=@$sheet;type=image/png" "$POLLS_WEBHOOK?wait=true")
  else
    code=$(curl -s -o "$OUT/resp" -w '%{http_code}' -H 'Content-Type: application/json' --data "$payload" "$POLLS_WEBHOOK?wait=true")
    # Remember each poll's message id so tally_polls.sh can read the votes later.
    [ "$code" = 200 ] && $PY -I - "$OUT/resp" "$DIR/sent.json" <<'EOF'
import json, os, sys
m = json.load(open(sys.argv[1]))
if m.get("poll"):
    p = sys.argv[2]
    sent = json.load(open(p)) if os.path.exists(p) else []
    sent.append({"id": m["id"], "question": m["poll"]["question"]["text"]})
    json.dump(sent, open(p, "w"), indent=1)
EOF
  fi
  echo "$(basename $f): HTTP $code"; sleep 1
done
rm -rf $OUT
