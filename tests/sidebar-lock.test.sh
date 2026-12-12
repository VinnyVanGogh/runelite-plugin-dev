#!/usr/bin/env bash
# Tests for scripts/sidebar-lock.sh. Plain shell (bash 3.2):
#
#   tests/sidebar-lock.test.sh
#
# Everything lives in a temp HOME with a fake profile. The real ~/.runelite is
# never read or written, and pgrep is a fake.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../scripts/sidebar-lock.sh"
PASSED=0
FAILED=0
CURRENT=""

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }
check() { local what=$1; shift; "$@" || fail "$CURRENT: $what"; }
contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }
lacks() { case "$1" in *"$2"*) printf '      unexpected: %s\n' "$2"; return 1 ;; esac; return 0; }
fails() { ! "$@" >/dev/null 2>&1; }

ORDER='runelite.sidebarOrder=net.runelite.client.plugins.config.Top,B\:1'
SIDE='runelite.sidebarSide=RIGHT'
FAV='sidebarfavorites.favoritesV1={"version"\:2,"favorites"\:[{"i"\:1}]}'

pgrep() { [ -e "$FAKE_STATE/running" ]; }
export -f pgrep

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/sidebar-lock-test.XXXXXX")"
	export HOME="$T/home"
	export FAKE_STATE="$T/fake"
	RL="$HOME/.runelite"
	mkdir -p "$RL/profiles2" "$RL/dev-loader" "$FAKE_STATE"
	P="$RL/profiles2/Main-42.properties"
	printf '#RuneLite configuration\nrunelite.externalPlugins=a,b\n%s\nrunelite.other=SECRET-OTHER\n%s\n%s\nzzz.last=1\n' \
		"$ORDER" "$SIDE" "$FAV" > "$P"
	printf '{"profiles":[{"id":1,"name":"Other","active":false},{"id":42,"name":"Main","active":true}]}' \
		> "$RL/profiles2/profiles.json"
	printf 'runelite.other=OTHER-PROFILE\n' > "$RL/profiles2/Other-1.properties"
}

teardown() { rm -rf "$T"; }

sb() { bash "$SCRIPT" "$@" 2>&1; }

it() {
	CURRENT=$1
	local before=$FAILED
	setup
	"$1"
	teardown
	if [ "$FAILED" = "$before" ]; then PASSED=$((PASSED + 1)); printf '  ok   %s\n' "$1"; else printf '  FAIL %s\n' "$1"; fi
}

lock_files() { ls -1 "$RL/dev-loader"/sidebar-lock-*.properties 2>/dev/null; }

# ------------------------------------------------------------------ tests

t_save_writes_only_the_sidebar_keys_from_the_active_profile() {
	local out lock
	out=$(sb save)
	check "exit 0" [ $? = 0 ]
	lock=$(lock_files | tail -n 1)
	check "lock file created" [ -n "$lock" ]
	check "exactly the 3 lines, in order" [ "$(cat "$lock")" = "$ORDER
$SIDE
$FAV" ]
	check "no other key leaked into the lock" lacks "$(cat "$lock")" "SECRET-OTHER"
	check "output names the keys" contains "$out" "runelite.sidebarOrder"
	check "output never prints values" lacks "$out" "RIGHT"
	check "output never prints other keys" lacks "$out" "SECRET-OTHER"
}

t_save_then_restore_round_trips_exactly() {
	cp "$P" "$T/orig"
	sb save >/dev/null
	# Damage all three keys, then restore.
	grep -v '^runelite.sidebarSide=\|^sidebarfavorites\.' "$P" | sed 's/^runelite.sidebarOrder=.*/runelite.sidebarOrder=DAMAGED/' > "$T/dmg"
	cp "$T/dmg" "$P"
	local out
	out=$(sb restore)
	check "restore exit 0" [ $? = 0 ]
	check "three keys back, exactly" [ "$(grep -E '^(runelite\.sidebarOrder|runelite\.sidebarSide|sidebarfavorites\.)' "$P")" = "$ORDER
$SIDE
$FAV" ]
	check "other keys untouched" grep -qx 'runelite.other=SECRET-OTHER' "$P"
	check "unrelated line order kept" [ "$(sed -n '2p' "$P")" = "runelite.externalPlugins=a,b" ]
	check "reports what changed" contains "$out" "runelite.sidebarOrder: value put back"
	check "reports missing keys added" contains "$out" "runelite.sidebarSide: was missing, added"
	check "never prints values" lacks "$out" "DAMAGED"
}

t_restore_is_a_noop_when_keys_match() {
	sb save >/dev/null
	cp -p "$P" "$T/before"
	local out
	out=$(sb restore)
	check "exit 0" [ $? = 0 ]
	check "says no change" contains "$out" "no change"
	check "profile byte-identical" cmp -s "$P" "$T/before"
	check "no backup made" [ -z "$(ls -A "$RL/dev-loader/backups" 2>/dev/null)" ]
}

t_restore_puts_back_a_deleted_sidebar_order() {
	sb save >/dev/null
	grep -v '^runelite.sidebarOrder=' "$P" > "$T/del" && cp "$T/del" "$P"
	check "precondition: key gone" fails grep -q '^runelite.sidebarOrder=' "$P"
	local out
	out=$(sb restore)
	check "exit 0" [ $? = 0 ]
	check "key is back, exactly" grep -qxF -- "$ORDER" "$P"
	check "reported as added" contains "$out" "runelite.sidebarOrder: was missing, added"
	check "side and favorites unchanged" grep -qxF -- "$SIDE" "$P"
	check "other keys untouched" grep -qx 'runelite.other=SECRET-OTHER' "$P"
}

t_restore_refuses_while_a_client_runs() {
	sb save >/dev/null
	grep -v '^runelite.sidebarOrder=' "$P" > "$T/del" && cp "$T/del" "$P"
	cp -p "$P" "$T/before"
	touch "$FAKE_STATE/running"
	local out rc
	out=$(sb restore)
	rc=$?
	check "non-zero exit" [ "$rc" != 0 ]
	check "says why" contains "$out" "RuneLite is running"
	check "profile untouched" cmp -s "$P" "$T/before"
	rm -f "$FAKE_STATE/running"
	out=$(sb restore)
	check "works once the client is closed" [ $? = 0 ]
	check "key back" grep -qxF -- "$ORDER" "$P"
}

t_restore_takes_the_newest_lock_or_a_given_one() {
	printf '%s\n' 'runelite.sidebarSide=LEFT' > "$RL/dev-loader/sidebar-lock-20260101-000000.properties"
	printf '%s\n' "$SIDE" > "$RL/dev-loader/sidebar-lock-20261231-000000.properties"
	local out
	sb restore >/dev/null
	check "newest lock used (the side matches the newest)" [ "$(grep '^runelite.sidebarSide=' "$P")" = "$SIDE" ]
	sb restore "$RL/dev-loader/sidebar-lock-20260101-000000.properties" >/dev/null
	check "given lock used" [ "$(grep '^runelite.sidebarSide=' "$P")" = "runelite.sidebarSide=LEFT" ]
	check "other keys untouched" grep -qxF -- "$ORDER" "$P"
	out=$(sb restore "$T/does-not-exist")
	check "missing lock file fails" [ $? != 0 ]
	check "names the problem" contains "$out" "lock file not found"
}

t_restore_without_any_lock_fails() {
	local out
	out=$(sb restore)
	check "non-zero exit" [ $? != 0 ]
	check "says what to do" contains "$out" "sidebar-lock.sh save"
}

t_profile_flag_overrides_the_active_profile() {
	printf '%s\n%s\n' "$SIDE" 'runelite.other=X' > "$RL/profiles2/Other-1.properties"
	local out
	out=$(sb save --profile "$RL/profiles2/Other-1.properties")
	check "exit 0" [ $? = 0 ]
	check "only the sidebar line saved" [ "$(cat "$(lock_files | tail -n 1)")" = "$SIDE" ]
	check "other key not saved" lacks "$(cat "$(lock_files | tail -n 1)")" "runelite.other"
}

for t in t_save_writes_only_the_sidebar_keys_from_the_active_profile t_save_then_restore_round_trips_exactly \
	t_restore_is_a_noop_when_keys_match t_restore_puts_back_a_deleted_sidebar_order \
	t_restore_refuses_while_a_client_runs t_restore_takes_the_newest_lock_or_a_given_one \
	t_restore_without_any_lock_fails t_profile_flag_overrides_the_active_profile; do
	it "$t"
done

printf '\n%d passed, %d failed\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
