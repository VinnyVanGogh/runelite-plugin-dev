#!/usr/bin/env bash
# Save and restore the Board's dragged sidebar order.
#
# RuneLite lets the user drag sidebar buttons and saves the result in the
# active profile (~/.runelite/profiles2/<name>-<id>.properties):
#
#   runelite.sidebarOrder      the button order
#   runelite.sidebarSide       which side of the window the sidebar is on
#   sidebarfavorites.*         Sidebar Favorites (sidebarfavorites.favoritesV1)
#
# Those are the only keys this touches. No plugin has a "Sidebar position"
# setting any more (lesson 20), so this order is the only control.
#
#   sidebar-lock.sh save [--profile FILE]
#       copy those lines from the active profile into
#       ~/.runelite/dev-loader/sidebar-lock-<YYYYmmdd-HHMMSS>.properties
#   sidebar-lock.sh restore [LOCK_FILE] [--profile FILE]
#       write them back from LOCK_FILE (default: the newest lock file).
#       Refuses while a RuneLite client is running; does nothing when the
#       profile already holds exactly those lines.
#
# The active profile is the one marked "active" in profiles2/profiles.json;
# --profile names one explicitly. Values are never printed, only key names and
# what happened to each. Other keys in the profile are never read or changed.
set -uo pipefail

RL_DIR="$HOME/.runelite"
PROFILES_DIR="$RL_DIR/profiles2"
STATE_DIR="$RL_DIR/dev-loader"
LOCK_GLOB="sidebar-lock-*.properties"

die() { printf 'sidebar-lock: %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }

usage() { sed -n '2,/^set -uo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

runelite_running() {
	pgrep -x RuneLite >/dev/null 2>&1 && return 0
	pgrep -f 'net\.runelite\.(client\.RuneLite|launcher\.Launcher)' >/dev/null 2>&1 && return 0
	pgrep -f 'PluginTest --developer-mode' >/dev/null 2>&1 && return 0
	pgrep -fi 'runelite-dev|RuneLite Dev' >/dev/null 2>&1
}

active_profile() {
	local json="$PROFILES_DIR/profiles.json"
	[ -f "$json" ] || die "no $json; pass --profile FILE"
	python3 -I - "$json" "$PROFILES_DIR" <<'PY' || exit 1
import json, os, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
active = [p for p in data.get("profiles", []) if p.get("active")]
if len(active) != 1:
    sys.exit("sidebar-lock: expected one active profile in profiles.json, found %d; pass --profile FILE" % len(active))
p = active[0]
print(os.path.join(sys.argv[2], "%s-%d.properties" % (p["name"], p["id"])))
PY
}

# extract <file>: the raw lines for the sidebar keys, in file order, unchanged.
extract() {
	awk '
	{
		line = $0
		if (index(line, "runelite.sidebarOrder=") == 1 || index(line, "runelite.sidebarSide=") == 1 ||
		    (index(line, "sidebarfavorites.") == 1 && index(line, "=") > 18)) print line
	}' "$1"
}

key_of() { printf '%s\n' "${1%%=*}"; }

cmd_save() {
	local profile=$1 stamp out lines
	[ -f "$profile" ] || die "profile not found: ${profile##*/}"
	lines=$(extract "$profile")
	[ -n "$lines" ] || die "${profile##*/} has no sidebar keys to save"
	mkdir -p "$STATE_DIR" || die "cannot create $STATE_DIR"
	stamp=$(date +%Y%m%d-%H%M%S)
	out="$STATE_DIR/sidebar-lock-$stamp.properties"
	[ ! -e "$out" ] || die "$out already exists; try again in a second"
	(umask 077; printf '%s\n' "$lines" > "$out") || die "could not write $out"
	say "saved from ${profile##*/} to ${out##*/}:"
	printf '%s\n' "$lines" | while IFS= read -r l; do say "  $(key_of "$l")"; done
}

cmd_restore() {
	local profile=$1 lock=$2 want have tmp key line backup
	runelite_running && die "RuneLite is running. Close every RuneLite client first: it rewrites the profile on exit."
	[ -f "$profile" ] || die "profile not found: ${profile##*/}"
	if [ -z "$lock" ]; then
		lock=$(ls -1 "$STATE_DIR"/$LOCK_GLOB 2>/dev/null | sort | tail -n 1)
		[ -n "$lock" ] || die "no $LOCK_GLOB in $STATE_DIR; run: sidebar-lock.sh save"
	fi
	[ -f "$lock" ] || die "lock file not found: $lock"
	want=$(extract "$lock")
	[ -n "$want" ] || die "${lock##*/} holds no sidebar keys"
	have=$(extract "$profile")
	if [ "$want" = "$have" ]; then
		say "no change: ${profile##*/} already matches ${lock##*/}"
		return 0
	fi

	mkdir -p "$STATE_DIR/backups" || die "cannot create $STATE_DIR/backups"
	backup="$STATE_DIR/backups/sidebar-restore-$(date +%Y%m%d-%H%M%S)-${profile##*/}"
	cp -p "$profile" "$backup" || die "could not back up ${profile##*/}"

	tmp="$profile.sidebar-lock.tmp"
	cp -p "$profile" "$tmp" || die "could not copy ${profile##*/}"
	# Replace each wanted key's first line in place (later duplicates go, since
	# the last one would win), append keys the profile lacks, touch nothing else.
	WANT="$want" awk '
	BEGIN {
		n = split(ENVIRON["WANT"], w, "\n")
		for (i = 1; i <= n; i++) { k = substr(w[i], 1, index(w[i], "=") - 1); line[k] = w[i]; order[i] = k }
	}
	{
		k = substr($0, 1, index($0, "=") - 1)
		if (index($0, "=") > 0 && (k in line)) {
			if (!(k in done)) print line[k]
			done[k] = 1
			next
		}
		print
	}
	END { for (i = 1; i <= n; i++) if (!(order[i] in done)) print line[order[i]] }' "$profile" > "$tmp" || { rm -f "$tmp"; die "rewrite failed"; }
	mv "$tmp" "$profile" || { rm -f "$tmp"; die "could not replace ${profile##*/}"; }

	say "restored into ${profile##*/} from ${lock##*/} (backup: ${backup##*/}):"
	while IFS= read -r line; do
		key=$(key_of "$line")
		if ! printf '%s\n' "$have" | grep -qxF -- "$line"; then
			if printf '%s\n' "$have" | grep -q "^$(printf '%s' "$key" | sed 's/[.[\*^$]/\\&/g')="; then
				say "  $key: value put back"
			else
				say "  $key: was missing, added"
			fi
		fi
	done <<< "$want"
}

CMD="${1:-}"
[ $# -gt 0 ] && shift
PROFILE="" LOCKFILE=""
while [ $# -gt 0 ]; do
	case "$1" in
	--profile) [ $# -ge 2 ] || die "--profile needs a file"; PROFILE=$2; shift 2 ;;
	-h | --help) usage; exit 0 ;;
	-*) die "unknown option: $1" ;;
	*) [ -z "$LOCKFILE" ] || die "unexpected argument: $1"; LOCKFILE=$1; shift ;;
	esac
done

case "$CMD" in
save)
	[ -z "$LOCKFILE" ] || die "save takes no file argument"
	[ -n "$PROFILE" ] || PROFILE=$(active_profile) || exit 1
	cmd_save "$PROFILE" ;;
restore)
	[ -n "$PROFILE" ] || PROFILE=$(active_profile) || exit 1
	cmd_restore "$PROFILE" "$LOCKFILE" ;;
-h | --help | help) usage ;;
*) usage >&2; exit 2 ;;
esac
