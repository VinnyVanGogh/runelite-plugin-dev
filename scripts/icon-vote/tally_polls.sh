#!/bin/zsh
# Tally the icon polls posted through $POLLS_WEBHOOK (never printed).
# Usage: tally_polls.sh [message-id ...]   (no ids: reads icon-vote/sent.json)
#        tally_polls.sh --fake <file.json>  (test the formatting on a saved message)
set -e
DIR="${ICON_VOTE_DATA:-$HOME/Documents/dev/plugin-icons-src/vote}"
PY="${PYTHON:-python3}"
OUT=$(mktemp -d)
if [ "$1" = "--fake" ]; then
  cp "$2" "$OUT/0.json"
else
  [ -n "$POLLS_WEBHOOK" ] || { echo "POLLS_WEBHOOK is not set in this shell"; exit 1; }
  ids=("$@")
  if [ ${#ids} -eq 0 ]; then
    [ -f "$DIR/sent.json" ] || { echo "No saved poll ids yet. Pass message ids: tally_polls.sh <id> <id> ..."; exit 1; }
    ids=($($PY -I -c 'import json,sys; print(" ".join(m["id"] for m in json.load(open(sys.argv[1]))))' "$DIR/sent.json"))
  fi
  i=0
  for id in $ids; do
    [[ "$id" =~ ^[0-9]+$ ]] || { echo "skipping non-numeric id: $id"; continue; }
    code=$(curl -s -o "$OUT/$i.json" -w '%{http_code}' "$POLLS_WEBHOOK/messages/$id")
    [ "$code" = 200 ] || { echo "message $id: HTTP $code (a webhook can only read messages it posted itself)"; rm -f "$OUT/$i.json"; }
    i=$((i+1)); sleep 0.5
  done
fi
$PY -I - "$OUT" <<'EOF'
import json, os, sys
d = sys.argv[1]
for f in sorted(os.listdir(d)):
    m = json.load(open(os.path.join(d, f)))
    p = m.get("poll")
    if not p:
        continue
    names = {a["answer_id"]: a["poll_media"].get("text", "?") for a in p["answers"]}
    res = p.get("results") or {}
    counts = {c["id"]: c["count"] for c in res.get("answer_counts", [])}
    rows = sorted(((counts.get(i, 0), n) for i, n in names.items()), key=lambda r: -r[0])
    total = sum(r[0] for r in rows)
    state = "closed" if res.get("is_finalized") else "open"
    print(f"\n{p['question']['text']}  ({total} votes, {state})")
    top = rows[0][0] if rows else 0
    for c, n in rows:
        mark = "  <- leading" if c and c == top else ""
        print(f"  {n:<10} {c:>3}{mark}")
EOF
rm -rf "$OUT"
