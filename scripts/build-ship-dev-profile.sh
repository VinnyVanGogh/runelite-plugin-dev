#!/usr/bin/env bash
# Build a RuneLite profile named "ship-dev": the Board's settings for OUR plugins,
# everything else (core RuneLite, Hub plugins, keybinds, layout) from a base
# profile (the other player's export; defaults to the Board's own).
#
#   build-ship-dev-profile.sh --board ~/GroupShip.properties [--base other.properties]
#   build-ship-dev-profile.sh --board ~/GroupShip.properties --dry-run
#
# What goes where
#   ours   = every key whose config group is the @ConfigGroup of one of our
#            plugins (read from each plugin's source, never hardcoded), plus the
#            plugin on/off keys `runelite.<name>` for our plugins. Taken from
#            --board. Our plugins are all forced ON. GIM Discord webhook keys are
#            included on purpose (Board's explicit choice, 2026-11-19).
#   rest   = every other key. Taken from --base (default: --board).
#   Our keys in --base and other keys in --board are ignored.
#
# Never copied, from either input (names listed in the report, values never):
#   * group `rsprofile`: RuneScape-profile metadata (displayName, accountHash,
#     type). ConfigManager: RSPROFILE_GROUP = "rsprofile", RSPROFILE_DISPLAY_NAME,
#     RSPROFILE_ACCOUNT_HASH, RSPROFILE_TYPE.
#   * any key scoped to one RuneScape profile, `<group>.rsprofile.<id>.<key>`
#     (ConfigManager.getWholeKey): per-account state, not settings.
#   * a key OUTSIDE our plugins whose last segment looks like a credential or
#     identity: password, token, secret, session, login, username, email,
#     displayname, accounthash... RuneLite itself defines no password or token
#     key in ConfigManager, PluginManager or RuneLiteConfig; this is a guard for
#     Hub plugins. The pattern is NOT applied inside our own groups (it would
#     drop settings like skillingSessionCount or autoResetSession).
#   * inside our own groups only the explicit OUR_SECRET_KEYS list: pairingToken
#     (a pairing secret). GIM Discord webhook keys stay in.
#   Plugin on/off state is `runelite.<lowercased configName or class simple name>`
#   (PluginManager.setPluginEnabled, RuneLiteConfig.GROUP_NAME = "runelite").
#
# Overrides (applied last, to our plugins only):
#   Combat & Skilling Vitals "Follow game volume" (alertFollowGameVolume) = off. The key name is looked up
#   in the plugin's @ConfigItem source by its display name. Not found = failure.
#
# Output: ship-dev.properties in a private folder (default ~/.runelite/ship-dev,
# mode 700, file mode 600), never the SMB share the Windows account reads.
#
# Options
#   --board FILE        Board's exported profile (required)
#   --base FILE         the other player's export (default: --board)
#   --out-dir DIR       private output folder
#   --plugins-dir DIR   where our plugin repos live
#                       (default: same as dev-loader.sh)
#   --allow-missing     skip a plugin repo that is not there (warns)
#   --dry-run           print counts per config group and every excluded key
#                       name; write nothing
set -euo pipefail
umask 077

PLUGIN_DIR="${DEV_LOADER_PLUGIN_DIR:-$HOME/Documents/dev/runelite_plugins/10-plugins-owned}"
OUT_DIR="$HOME/.runelite/ship-dev"
BOARD="" BASE="" DRY=0 ALLOW_MISSING=0

# slug prefix of the repo directory under PLUGIN_DIR : label
SLUGS="group-ironman combat-vitals questpath bank-views return-sets player-compare build-guard"
# Overrides: repo slug|config item display name|value
OVERRIDES='combat-vitals|Follow game volume|false'
# Keys inside our own groups that are secrets and stay out (last key segment,
# space separated). pairingToken is a pairing secret, not a setting.
OUR_SECRET_KEYS="pairingToken"

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }

while [ $# -gt 0 ]; do
	case "$1" in
	--board) [ $# -ge 2 ] || die "--board needs a file"; BOARD=$2; shift 2 ;;
	--base) [ $# -ge 2 ] || die "--base needs a file"; BASE=$2; shift 2 ;;
	--out-dir) [ $# -ge 2 ] || die "--out-dir needs a folder"; OUT_DIR=$2; shift 2 ;;
	--plugins-dir) [ $# -ge 2 ] || die "--plugins-dir needs a folder"; PLUGIN_DIR=$2; shift 2 ;;
	--allow-missing) ALLOW_MISSING=1; shift ;;
	--dry-run) DRY=1; shift ;;
	-h | --help) sed -n '2,50p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	*) die "unknown option: $1" ;;
	esac
done

[ -n "$BOARD" ] || die "--board FILE is required (the Board's exported profile)"
[ -f "$BOARD" ] || die "not a file: $BOARD"
if [ -n "$BASE" ]; then [ -f "$BASE" ] || die "not a file: $BASE"; else BASE=$BOARD; fi
[ -d "$PLUGIN_DIR" ] || die "no plugin folder: $PLUGIN_DIR (use --plugins-dir)"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/ship-dev.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
: > "$WORK/groups.txt"
: > "$WORK/enabled.txt"
: > "$WORK/overrides.txt"

# ------------------------------------------------------- read our plugin source

flat() { find "$1" -name '*.java' -type f -exec cat {} + 2>/dev/null | tr '\r\n' '  '; }

# groups_in <text with annotations> <text to look constants up in>
groups_in() {
	local ann=$1 lookup=$2 hit arg id val
	printf '%s' "$ann" | { grep -oE '@ConfigGroup\([^)]*\)' || true; } | while IFS= read -r hit; do
		arg=${hit#@ConfigGroup(}
		arg=${arg%)}
		arg=$(printf '%s' "$arg" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
		case "$arg" in
		\"*\") printf '%s\n' "$arg" | sed -E 's/^"//; s/"$//' ;;
		*)
			id=${arg##*.}
			val=$(printf '%s' "$lookup" | { grep -oE "(^|[^A-Za-z0-9_])$id[[:space:]]*=[[:space:]]*\"[^\"]*\"" || true; } | head -1 | sed -E 's/^[^"]*"//; s/"$//')
			[ -n "$val" ] || echo "UNRESOLVED:$arg"
			[ -z "$val" ] || printf '%s\n' "$val"
			;;
		esac
	done
}

# plugin_names <dir>: lowercased on/off key name of each @PluginDescriptor class
plugin_names() {
	local f
	find "$1" -name '*.java' -type f | while IFS= read -r f; do
		grep -q '@PluginDescriptor' "$f" || continue
		tr '\r\n' '  ' < "$f" | awk '{
			i = index($0, "@PluginDescriptor"); if (!i) next
			seg = substr($0, i); j = index(seg, " class "); if (!j) next
			desc = substr(seg, 1, j); rest = substr(seg, j + 7)
			sub(/^ +/, "", rest); split(rest, w, /[^A-Za-z0-9_]/)
			name = w[1]
			if (match(desc, /configName[ ]*=[ ]*"[^"]*"/)) {
				c = substr(desc, RSTART, RLENGTH); sub(/^[^"]*"/, "", c); sub(/"$/, "", c)
				if (c != "") name = c
			}
			if (name != "") print tolower(name)
		}'
	done
}

# item_key <dir> <display name>: keyName of the @ConfigItem with that name
item_key() {
	flat "$1" | awk -v want="$2" '{
		s = $0; w = tolower(want)
		while ((i = index(s, "@ConfigItem(")) > 0) {
			s = substr(s, i + 12); j = index(s, ";"); seg = (j ? substr(s, 1, j) : s)
			if (match(tolower(seg), "[^a-z]name[ ]*=[ ]*\"" w "\"") && match(seg, /keyName[ ]*=[ ]*"[^"]*"/)) {
				k = substr(seg, RSTART, RLENGTH); sub(/^[^"]*"/, "", k); sub(/"$/, "", k); print k; exit
			}
		}
	}'
}

dir_for() { # dir_for <slug prefix>
	local d
	for d in "$PLUGIN_DIR/$1"*; do
		[ -d "$d/src/main/java" ] && { printf '%s\n' "$d"; return 0; }
	done
	return 1
}

missing=""
for slug in $SLUGS; do
	if ! d=$(dir_for "$slug"); then
		missing="$missing $slug"
		continue
	fi
	text=$(flat "$d/src/main/java")
	found=$(groups_in "$text" "$text")
	case "$found" in *UNRESOLVED:*) die "$slug: @ConfigGroup argument is not a string literal or a constant I can read: ${found#*UNRESOLVED:}" ;; esac
	[ -n "$found" ] || die "$slug: no @ConfigGroup found under $d/src/main/java"
	printf '%s\n' "$found" | while IFS= read -r g; do printf '%s\t%s\n' "$slug" "$g"; done >> "$WORK/groups.txt"
	plugin_names "$d/src/main/java" >> "$WORK/enabled.txt"
done
if [ -n "$missing" ]; then
	if [ "$ALLOW_MISSING" = 1 ]; then
		warn "no repo under $PLUGIN_DIR for:$missing (skipped, --allow-missing)"
	else
		die "no repo under $PLUGIN_DIR for:$missing (use --plugins-dir, or --allow-missing)"
	fi
fi
[ -s "$WORK/groups.txt" ] || die "found no config groups of ours under $PLUGIN_DIR"
sort -u "$WORK/enabled.txt" -o "$WORK/enabled.txt"
cut -f2 "$WORK/groups.txt" | sort -u > "$WORK/our-groups.txt"

# overrides: slug|item name|value -> group.keyName=value
printf '%s\n' "$OVERRIDES" | while IFS='|' read -r slug label val; do
	[ -n "$slug" ] || continue
	d=$(dir_for "$slug") || { warn "override '$label' skipped: no $slug repo"; continue; }
	key=$(item_key "$d/src/main/java" "$label")
	[ -n "$key" ] || die "$slug: no @ConfigItem named \"$label\" with a literal keyName; cannot apply the override"
	n=$(grep -c "^$slug	" "$WORK/groups.txt" || true)
	[ "$n" = 1 ] || die "$slug: has $n config groups; cannot tell which one holds \"$label\""
	g=$(grep "^$slug	" "$WORK/groups.txt" | cut -f2)
	printf '%s.%s=%s\n' "$g" "$key" "$val" >> "$WORK/overrides.txt"
done

# --------------------------------------------------------------------- merge

cp "$BOARD" "$WORK/board.in"
cp "$BASE" "$WORK/base.in"

SECRET_KEYS="$OUR_SECRET_KEYS" OUT="$WORK/out.properties" REP="$WORK/report.tsv" GROUPS_F="$WORK/our-groups.txt" \
	ENABLED_F="$WORK/enabled.txt" OVERRIDES_F="$WORK/overrides.txt" \
	BOARD_F="$WORK/board.in" BASE_F="$WORK/base.in" \
	awk '
function keyend(s,   i, n, c) {
	n = length(s)
	for (i = 1; i <= n; i++) {
		c = substr(s, i, 1)
		if (c == "\\") { i++; continue }
		if (c == "=" || c == ":") return i
	}
	return 0
}
function reason(key, ours,   last, lk, i) {
	split(key, p, ".")
	if (p[1] == "rsprofile") return "rsprofile-metadata"
	if (index(key, ".rsprofile.")) return "rsprofile-scoped"
	last = key; while ((i = index(last, ".")) > 0) last = substr(last, i + 1)
	lk = tolower(last)
	if (ours) return (lk in secretkey) ? "pairing-secret" : ""
	if (lk ~ /password|passwd|token|secret|credential|apikey|api_key|jwt|session|accounthash|displayname|username|email|login/) return "credential-or-identity-name"
	return ""
}
BEGIN {
	out = ENVIRON["OUT"]; rep = ENVIRON["REP"]
	# explicit secrets inside our own groups (lowercased last key segment)
	nsk = split(tolower(ENVIRON["SECRET_KEYS"]), sk, " "); for (si = 1; si <= nsk; si++) secretkey[sk[si]] = 1
	while ((getline l < ENVIRON["GROUPS_F"]) > 0) if (l != "") ourg[l] = 1
	while ((getline l < ENVIRON["ENABLED_F"]) > 0) if (l != "") en[l] = 1
	while ((getline l < ENVIRON["OVERRIDES_F"]) > 0) {
		i = index(l, "="); if (i > 0) { ov[substr(l, 1, i - 1)] = substr(l, i + 1) }
	}
	print "" > out; print "" > rep
	bf = ENVIRON["BOARD_F"]; sf = ENVIRON["BASE_F"]
}
{
	sub(/\r$/, "")
	raw = $0
	line = $0; sub(/^[ \t]+/, "", line)
	if (line == "" || substr(line, 1, 1) == "#" || substr(line, 1, 1) == "!") next
	e = keyend(line)
	if (e < 2) { malformed++; next }
	key = substr(line, 1, e - 1); val = substr(line, e + 1)
	split(key, p, "."); grp = p[1]
	isen = 0
	if (grp == "runelite") { nm = substr(key, 10); if (tolower(nm) in en) isen = 1 }
	ours = ((grp in ourg) || isen) ? 1 : 0
	r = reason(key, ours)
	if (r != "") {
		if (!((r SUBSEP key) in xs)) { xs[r SUBSEP key] = 1; printf "X\t%s\t%s\n", r, key > rep }
		next
	}
	# The dragged sidebar order is carried through from the Board export,
	# byte-for-byte (the raw line, not a rebuilt key=value), never taken from
	# the other player export and never reordered or dropped.
	sidebar = (key == "runelite.sidebarOrder" || key == "runelite.sidebarSide" || grp == "sidebarfavorites") ? 1 : 0
	if (sidebar) { if (FILENAME == bf) src = "board"; else next }
	else if (FILENAME == bf && ours) { src = "board" }
	else if (FILENAME == sf && !ours) { src = "base" }
	else next
	if (isen) val = "true"
	if (src == "board" && (key in ov)) { val = ov[key]; ovseen[key] = 1 }
	if (!(key in keep)) order[++n] = key
	keep[key] = sidebar ? raw : key "=" val; ksrc[key] = src; kgrp[key] = grp
}
END {
	for (k in ov) if (!(k in keep) || !(k in ovseen)) {
		split(k, p, "."); if (!(k in keep)) order[++n] = k
		keep[k] = k "=" ov[k]; ksrc[k] = "board"; kgrp[k] = p[1]; ovseen[k] = 1
	}
	for (nm in en) {
		k = "runelite." nm
		if (!(k in keep)) { order[++n] = k; keep[k] = k "=true"; ksrc[k] = "board"; kgrp[k] = "runelite"; printf "F\tplugin-enabled-added\t%s\n", k > rep }
	}
	for (i = 1; i <= n; i++) {
		k = order[i]; print keep[k] > out
		printf "K\t%s\t%s\t%s\n", ksrc[k], kgrp[k], k > rep
	}
	for (k in ovseen) printf "O\toverride-applied\t%s\n", k > rep
	if (malformed) printf "M\tmalformed-lines\t%d\n", malformed > rep
}' "$WORK/board.in" "$WORK/base.in"

# -------------------------------------------------------------------- report

echo "ship-dev profile"
echo "  board: $BOARD"
if [ "$BASE" = "$BOARD" ]; then echo "  base : (same as board)"; else echo "  base : $BASE"; fi
echo
echo "Keys per config group (count only; values are never printed):"
awk -F'\t' '$1 == "K" { c[$3 "\t" $2]++ } END { for (k in c) { split(k, a, "\t"); printf "  %-32s %-6s %d\n", a[1], a[2], c[k] } }' "$WORK/report.tsv" | sort
echo
total=$(grep -c '^K' "$WORK/report.tsv" || true)
echo "Total kept: $total"

while IFS= read -r g; do
	grep -q "^K	board	$g	" "$WORK/report.tsv" || warn "none of the Board's keys for config group '$g' (is the export from a client that has it?)"
done < "$WORK/our-groups.txt"

echo
echo "Excluded key names (never copied from either input):"
if grep -q '^X' "$WORK/report.tsv"; then
	awk -F'\t' '$1 == "X" { printf "  [%s] %s\n", $2, $3 }' "$WORK/report.tsv" | sort
else
	echo "  (none)"
fi
awk -F'\t' '$1 == "M" { printf "\nMalformed lines skipped: %s\n", $3 }' "$WORK/report.tsv"
awk -F'\t' '$1 == "F" { printf "Added (was missing, forced on): %s\n", $3 }' "$WORK/report.tsv" | sort
awk -F'\t' '$1 == "O" { printf "Override applied: %s\n", $3 }' "$WORK/report.tsv" | sort

if [ "$DRY" = 1 ]; then
	echo
	echo "Dry run: nothing written."
	exit 0
fi

# ------------------------------------------------------------- private output

# Every check runs on the real path BEFORE anything is created, so a rejected
# folder is never left behind. The folder may not exist yet: resolve its
# nearest existing ancestor and append the parts still to be created.
[ -L "$OUT_DIR" ] && die "$OUT_DIR is a symlink"
anc=$OUT_DIR
rest=
while [ ! -d "$anc" ]; do
	[ -e "$anc" ] && die "$anc exists and is not a folder"
	part=$(basename "$anc")
	case "$part" in . | ..) die "--out-dir must not use '.' or '..' in a part that does not exist yet: $OUT_DIR" ;; esac
	rest="/$part$rest"
	anc=$(dirname "$anc")
done
base=$(cd "$anc" && pwd -P)
[ "$base" = / ] && base=
OUT_REAL="${base}${rest}"
[ -n "$OUT_REAL" ] || OUT_REAL=/
case "$OUT_REAL" in
/Users/Shared | /Users/Shared/*) die "$OUT_REAL is under /Users/Shared; the output holds webhooks and must not sit where the Windows share account reads" ;;
esac
for share in "${DEV_LOADER_SHARE_DIR:-}" "${RL_SHARE_DIR:-}"; do
	[ -n "$share" ] && [ -d "$share" ] || continue
	s=$(cd "$share" && pwd -P)
	case "$OUT_REAL" in "$s" | "$s"/*) die "$OUT_REAL is inside the share folder $s" ;; esac
done
mkdir -p "$OUT_REAL"
[ "$(cd "$OUT_REAL" && pwd -P)" = "$OUT_REAL" ] || die "$OUT_REAL changed while it was being created"
[ "$(stat -f '%u' "$OUT_REAL")" = "$(id -u)" ] || die "$OUT_REAL is not owned by you"
chmod 700 "$OUT_REAL"

FINAL="$OUT_REAL/ship-dev.properties"
[ -L "$FINAL" ] && die "$FINAL is a symlink"
tmp=$(mktemp "$OUT_REAL/.ship-dev.XXXXXX")
cp "$WORK/out.properties" "$tmp"
chmod 600 "$tmp"
mv -f "$tmp" "$FINAL"

cat <<EOF

Wrote $FINAL (mode 600, folder mode 700). It holds the GIM Discord webhooks:
keep it out of the share folder and out of git.

Import:
  1. Open RuneLite and open the Profiles panel (the profile switcher).
  2. Profiles -> Import, and pick the file above. The profile is named after
     the file: ship-dev. If it shows under another name, rename it there.
  3. Switch to ship-dev.
EOF
