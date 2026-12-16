#!/usr/bin/env bash
#
# Tests for scripts/ProgressWindow.java, the "RuneLite Dev" loading window.
# Plain shell:   tests/progress-window.test.sh
#
# Needs a JDK 11+ (it runs the single .java file). No display is needed or used: the
# close rules run as the window's own --selftest, and the drawing is rendered offscreen
# to a PNG (--render). What these tests CANNOT show is the window on a real screen;
# the PR says so, and the Board's own launch is the check for that.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../scripts/ProgressWindow.java"
PASSED=0
FAILED=0
CURRENT=""

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }

check() { # check <description> <command...>
	local what=$1
	shift
	if "$@"; then return 0; fi
	fail "$CURRENT: $what"
}

contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }

command -v java >/dev/null 2>&1 || { echo "no java on PATH: skipped"; exit 0; }

run_test() {
	CURRENT=$1
	local before=$FAILED
	T="$(mktemp -d "${TMPDIR:-/tmp}/progress-window-test.XXXXXX")"
	"$1"
	rm -rf "$T"
	if [ "$FAILED" = "$before" ]; then
		printf '  ok    %s\n' "$1"
		PASSED=$((PASSED + 1))
	else
		printf '  FAIL  %s\n' "$1"
	fi
}

win() { java -Djava.awt.headless=true "$SRC" "$@" 2>&1 | grep -v '^Picked up JAVA_TOOL_OPTIONS'; }

png_signature_ok() { [ "$(head -c 4 "$1" | tail -c 3)" = PNG ]; }

test_close_rules_and_status_parsing() {
	local out rc=0
	out=$(win --selftest) || rc=$?
	check "selftest succeeds" [ "$rc" -eq 0 ]
	check "status cannot redirect Show log" contains "$out" "PASS: status cannot redirect Show log"
	check "fallback closes without a native watcher" contains "$out" "PASS: exec handoff closes"
	check "failed exec wins" contains "$out" "PASS: failed exec keeps the log button"
	check "selftest ran" contains "$out" "PASS: done closes it"
	check "old pane ignores later launches" contains "$out" "PASS: retry belongs to a different launch"
	check "failure goes to the replacement pane" contains "$out" "PASS: replacement owns failure"
	check "reused PID is not the original loader" contains "$out" "PASS: no new owner after PID reuse"
	check "no selftest failure" bash -c '[[ "$1" != *FAIL:* ]]' _ "$out"
	check "failure stays up, then closes after the fail-close seconds" contains "$out" "PASS: failed: closes after the fail-close seconds"
	check "closes when the loader dies without a word" contains "$out" "PASS: loader gone, 3rd poll: closes"
	check "failure survives the loader exiting first" contains "$out" "PASS: failed: loader already gone, still up"
	check "hand-over: stays up while the launcher lives" contains "$out" "PASS: hand-over: launcher alive on Starting: stays up"
	check "hand-over: closes on the launcher's done" contains "$out" "PASS: hand-over: the launcher's done closes it"
	check "hand-over: closes when the launcher dies (JVM failed)" contains "$out" "PASS: hand-over: the JVM failed and the launcher is gone: closes"
}

test_building_state_draws_text_and_bar() {
	local out
	out=$(win --render "$T/b.png" building 64 "Building Quest Route (9 of 11)")
	check "rendered" contains "$out" "rendered $T/b.png 440x120"
	check "png written" [ -s "$T/b.png" ]
	check "is a png" png_signature_ok "$T/b.png"
	local colors
	colors=$(printf '%s' "$out" | sed -n 's/.* colors=//p')
	check "not a blank image (colors=$colors)" [ "${colors:-0}" -gt 20 ]
}

test_failed_state_draws_differently_with_the_log_button() {
	win --render "$T/b.png" building 64 "Building Combat Vitals (3 of 11)" >/dev/null
	win --render "$T/f.png" failed 100 "Building Combat Vitals failed" >/dev/null
	check "failed png written" [ -s "$T/f.png" ]
	check "failed looks different from building" bash -c '! cmp -s "$1" "$2"' _ "$T/b.png" "$T/f.png"
}

test_text_with_markup_is_data() {
	local out
	out=$(win --render "$T/x.png" building 10 "<b>Evil</b> & <script>x</script>")
	check "rendered without error" contains "$out" "rendered"
}

test_no_args_prints_usage_and_exits_2() {
	local rc=0
	java -Djava.awt.headless=true "$SRC" >/dev/null 2>&1 || rc=$?
	check "usage exit code" [ "$rc" = 2 ]
}

# ---------------------------------------------------------------------- run

TESTS=${ONLY:-$(declare -F | awk '{print $3}' | grep '^test_')}
for t in $TESTS; do run_test "$t"; done
printf '\n%d passed, %d failed checks\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
