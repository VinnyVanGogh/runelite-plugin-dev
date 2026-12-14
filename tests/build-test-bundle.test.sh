#!/usr/bin/env bash
# Tests for scripts/build-test-bundle.sh and tools/windows/Run-TestBundle.cmd.
# Plain shell (bash 3.2):
#
#   tests/build-test-bundle.test.sh
#
# Everything lives in a temp dir with fake plugin repos and a fake gradlew.
# HOME points into the temp dir, so the real ~/.runelite is never touched.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../scripts/build-test-bundle.sh"
LAUNCHER="$HERE/../tools/windows/Run-TestBundle.cmd"
PASSED=0
FAILED=0
CURRENT=""

PLUGINS="quest-route-plugin group-ironman-plugin discord-relay-plugin player-compare-plugin group-shopping-plugin skill-boosts-plugin build-guard-plugin combat-vitals-plugin"

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }
check() { local what=$1; shift; "$@" || fail "$CURRENT: $what"; }
contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }
lacks() { case "$1" in *"$2"*) printf '      unexpected: %s\n' "$2"; return 1 ;; esac; return 0; }
fails() { ! "$@" >/dev/null 2>&1; }

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/build-test-bundle-test.XXXXXX")"
	export HOME="$T/home"
	mkdir -p "$HOME/.runelite"
	printf 'runelite.sidebarOrder=KEEP-ME\n' > "$HOME/.runelite/settings.properties"
	ROOT="$T/plugins"
	mkdir -p "$ROOT"
	for p in $PLUGINS; do
		mkdir -p "$ROOT/$p"
		(
			cd "$ROOT/$p" || exit 1
			git init -q .
			# fake build: `jar` writes a thin zip; any other task (shadowJar) fails
			printf '#!/bin/sh\n[ "$2" = jar ] || exit 2\nset -e\nmkdir -p build/libs build/stage/com/example\nprintf "jar-of-%s" > build/stage/com/example/P.class\nrm -f build/libs/%s-1.0.jar\n(cd build/stage && zip -qr ../libs/%s-1.0.jar .)\n' "$p" "$p" "$p" > gradlew
			chmod +x gradlew
			printf 'build/\n' > .gitignore
			git add . && git -c user.name=t -c user.email=t@example.invalid commit -q -m init
		)
	done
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

sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'; else shasum -a 256 "$1" | awk '{print $1}'; fi; }

# ------------------------------------------------------------------ tests

t_dry_run_lists_all_eight_with_commits() {
	local out p c
	out=$(sb v-1 --dry-run --plugins-root "$ROOT")
	for p in $PLUGINS; do
		check "lists $p" contains "$out" "$p"
		c=$(git -C "$ROOT/$p" rev-parse --short=12 HEAD)
		check "$p commit" contains "$out" "$c"
	done
	check "no jar built" fails test -e "$ROOT/quest-route-plugin/build"
	check "no staging folder" fails test -e "$HERE/../build/test-bundle/v-1"
}

t_requires_tag() {
	check "no tag fails" fails bash "$SCRIPT" --dry-run --plugins-root "$ROOT"
}

t_rejects_bad_tag() {
	check "tag with slash" fails bash "$SCRIPT" 'a/b' --dry-run --plugins-root "$ROOT"
	check "tag with space" fails bash "$SCRIPT" 'a b' --dry-run --plugins-root "$ROOT"
}

t_missing_plugin_fails() {
	rm -rf "$ROOT/combat-vitals-plugin"
	check "missing dir fails" fails bash "$SCRIPT" v-1 --dry-run --plugins-root "$ROOT"
}

t_build_produces_bundle() {
	local out="$T/out" log p
	log=$(sb bundle-test-1 --plugins-root "$ROOT" --out "$out")
	for p in $PLUGINS; do
		check "$p.jar" test -f "$out/$p.jar"
	done
	check "SHA256SUMS" test -f "$out/SHA256SUMS"
	check "manifest" test -f "$out/BUNDLE-MANIFEST.txt"
	check "launcher" test -f "$out/Run-TestBundle.cmd"
	check "8 sums" test "$(wc -l < "$out/SHA256SUMS" | tr -d ' ')" = 8
	check "prints gh command" contains "$log" "gh release create bundle-test-1"
	check "does not run gh" lacks "$log" "Created release"
}

t_sums_verify_on_fake_jars() {
	local out="$T/out" p line want got
	sb v-2 --plugins-root "$ROOT" --out "$out" >/dev/null
	for p in $PLUGINS; do
		line=$(grep "  $p.jar\$" "$out/SHA256SUMS")
		want=${line%% *}
		got=$(sha "$out/$p.jar")
		check "$p hash matches" test "$want" = "$got"
	done
	# tamper: verification must notice
	printf 'x' >> "$out/quest-route-plugin.jar"
	line=$(grep '  quest-route-plugin.jar$' "$out/SHA256SUMS")
	check "tamper detected" test "${line%% *}" != "$(sha "$out/quest-route-plugin.jar")"
}

t_manifest_has_commit_and_repo() {
	local out="$T/out" p c m
	git -C "$ROOT/quest-route-plugin" remote add origin https://github.com/example/quest-route-plugin.git
	sb v-3 --plugins-root "$ROOT" --out "$out" >/dev/null
	m=$(cat "$out/BUNDLE-MANIFEST.txt")
	for p in $PLUGINS; do
		c=$(git -C "$ROOT/$p" rev-parse HEAD)
		check "$p full sha" contains "$m" "$c"
	done
	check "repo url" contains "$m" "https://github.com/example/quest-route-plugin.git"
}

t_dirty_tree_refused() {
	printf 'x' > "$ROOT/quest-route-plugin/new.txt"
	check "dirty refused" fails bash "$SCRIPT" v-4 --plugins-root "$ROOT" --out "$T/out"
	check "allow-dirty works" bash "$SCRIPT" v-4 --plugins-root "$ROOT" --out "$T/out2" --allow-dirty
}

t_nonempty_out_refused() {
	mkdir -p "$T/out"; printf 'x' > "$T/out/keep"
	check "nonempty out refused" fails bash "$SCRIPT" v-5 --plugins-root "$ROOT" --out "$T/out"
	check "file untouched" test -f "$T/out/keep"
}

t_launcher_pinned_with_crlf() {
	local out="$T/out" cmd sums
	sb v-6 --plugins-root "$ROOT" --out "$out" >/dev/null
	cmd=$(cat "$out/Run-TestBundle.cmd")
	sums=$(sha "$out/SHA256SUMS")
	check "tag pinned" contains "$cmd" "\$ReleaseTag = 'v-6'"
	check "sums pinned" contains "$cmd" "\$SumsSha256 = '$sums'"
	check "no placeholders left" lacks "$cmd" "@@TAG@@"
	check "no sums placeholder left" lacks "$cmd" "@@SUMS_SHA256@@"
	check "CRLF endings" grep -q "$(printf '\r')" "$out/Run-TestBundle.cmd"
}

t_launcher_template_check() {
	local cmd
	cmd=$(cat "$LAUNCHER")
	check "polyglot header" contains "$cmd" "<# : Run-TestBundle.cmd"
	check "PS 5.1 safe overwrite helper" contains "$cmd" "function Move-Replace"
	check "helper removes destination first" contains "$cmd" 'Remove-Item -LiteralPath $To -Force'
	check "no raw Move-Item -Force" bash -c '! grep -v "^[[:space:]]*#" "$1" | grep -q "Move-Item.*-Force"' _ "$LAUNCHER"
	check "closing marker" contains "$cmd" "#>"
	check "tag placeholder" contains "$cmd" "@@TAG@@"
	check "sums placeholder" contains "$cmd" "@@SUMS_SHA256@@"
	check "release url" contains "$cmd" "https://github.com/VinnyVanGogh/runelite-plugin-dev/releases/download/"
	check "sideload dir" contains "$cmd" "sideloaded-plugins"
	check "developer mode" contains "$cmd" "--developer-mode"
	check "assertions on" contains "$cmd" "'-ea'"
	# the client is started directly: RuneLite.exe ignores --developer-mode
	check "client main class" contains "$cmd" "net.runelite.client.RuneLite"
	check "client jars dir" contains "$cmd" "repository2"
	check "bundled java" contains "$cmd" "jre\\bin\\javaw.exe"
	check "exe not started" lacks "$cmd" "Start-Process -FilePath \$exe"
	check "backup" contains "$cmd" ".bak"
	check "hash check" contains "$cmd" "Assert-Sha256"
	check "GIM note" contains "$cmd" "GIM Utilities"
	check "refuses template" contains "$cmd" "unfilled template"
	# never reads or writes settings, profiles or the sidebar order
	check "no sidebarOrder write" lacks "$cmd" "sidebarOrder"
	check "no profiles2" lacks "$cmd" "profiles2"
	check "no settings.properties" lacks "$cmd" "settings.properties"
	# balanced braces and parens in the PowerShell part (cheap syntax check)
	check "braces balance" test "$(printf '%s' "$cmd" | tr -cd '{' | wc -c)" = "$(printf '%s' "$cmd" | tr -cd '}' | wc -c)"
	check "parens balance" test "$(printf '%s' "$cmd" | tr -cd '(' | wc -c)" = "$(printf '%s' "$cmd" | tr -cd ')' | wc -c)"
}

t_launcher_jagexauth_and_file_lock() {
	local code auth_line cp_line
	code=$(grep -v '^[[:space:]]*#' "$LAUNCHER" | grep -v '^[[:space:]]*rem ')
	check "Find-JagexAuth helper" contains "$code" "function Find-JagexAuth"
	check "TB_JAGEXAUTH override" contains "$code" '$env:TB_JAGEXAUTH'
	check "checks jagexauth.exe" contains "$code" "jagexauth.exe"
	check "checks JagexAuth*.exe" contains "$code" "JagexAuth*.exe"
	check "checks repository2 jagexauth*.jar" contains "$code" "jagexauth*.jar"
	check "passes -Drunelite.jagexauth=" contains "$code" '"-Drunelite.jagexauth='
	auth_line=$(printf '%s\n' "$code" | grep -n -- '-Drunelite\.jagexauth=' | head -n 1 | cut -d: -f1)
	cp_line=$(printf '%s\n' "$code" | grep -n -- "'-cp'" | head -n 1 | cut -d: -f1)
	check "-Drunelite.jagexauth= before -cp" test -n "$auth_line" -a -n "$cp_line" -a "${auth_line:-999999}" -lt "${cp_line:-0}"
	check "jagexauth missing note" contains "$code" "Note: jagexauth.exe not found; if Add Jagex Account fails, add your account once in normal RuneLite first."
	check "catches IOException for file lock" contains "$code" "[System.IO.IOException]"
	check "friendly close-RuneLite lock message" contains "$code" "Close RuneLite first (a jar in sideloaded-plugins is still open). If no RuneLite window is visible, close javaw.exe in Task Manager and run this again."
}

t_real_runelite_untouched() {
	local before after
	before=$(cat "$HOME/.runelite/settings.properties")
	sb v-7 --plugins-root "$ROOT" --out "$T/out" >/dev/null
	after=$(cat "$HOME/.runelite/settings.properties")
	check "settings unchanged" test "$before" = "$after"
	check "no sideload dir created" fails test -e "$HOME/.runelite/sideloaded-plugins"
}

t_no_build_needs_existing_jar() {
	check "no jar fails" fails bash "$SCRIPT" v-8 --no-build --plugins-root "$ROOT" --out "$T/out"
	rm -rf "$T/out"
	for p in $PLUGINS; do mkdir -p "$ROOT/$p/build/libs"; mkjar "$ROOT/$p/build/libs/$p-0.9.jar" com/example/P.class; done
	check "existing jar ok" bash "$SCRIPT" v-8 --no-build --plugins-root "$ROOT" --out "$T/out"
}

# mkjar <jar> <entry>...: a real zip with the given empty entries
mkjar() {
	local jar=$1 d e; shift
	d=$(mktemp -d "${TMPDIR:-/tmp}/mkjar.XXXXXX")
	for e in "$@"; do mkdir -p "$d/$(dirname "$e")"; : > "$d/$e"; done
	(cd "$d" && zip -qr "$jar" .)
	rm -rf "$d"
}

t_shadow_jar_ignored_and_not_built() {
	local p=quest-route-plugin
	mkdir -p "$ROOT/$p/build/libs"
	mkjar "$ROOT/$p/build/libs/$p-1.0-all.jar" net/runelite/client/RuneLite.class
	check "thin build wins over stale -all" bash "$SCRIPT" v-9 --only $p --plugins-root "$ROOT" --out "$T/out"
	check "manifest names thin jar" contains "$(cat "$T/out/BUNDLE-MANIFEST.txt")" "$p-1.0.jar"
	check "no all jar in manifest" lacks "$(cat "$T/out/BUNDLE-MANIFEST.txt")" "-all.jar"
}

t_no_build_refuses_fat_jar() {
	local p=quest-route-plugin
	mkdir -p "$ROOT/$p/build/libs"
	mkjar "$ROOT/$p/build/libs/$p-1.0.jar" com/example/P.class net/runelite/client/RuneLite.class
	check "fat jar refused" fails bash "$SCRIPT" v-10 --only $p --no-build --plugins-root "$ROOT" --out "$T/out"
}

t_no_build_refuses_eawt_jar() {
	local p=quest-route-plugin
	mkdir -p "$ROOT/$p/build/libs"
	mkjar "$ROOT/$p/build/libs/$p-1.0.jar" com/example/P.class com/apple/eawt/FullScreenAdapter.class
	check "com/apple/eawt refused" fails bash "$SCRIPT" v-13 --only $p --no-build --plugins-root "$ROOT" --out "$T/out"
}

t_no_build_refuses_macos_jar() {
	local p=quest-route-plugin
	mkdir -p "$ROOT/$p/build/libs"
	mkjar "$ROOT/$p/build/libs/$p-1.0.jar" com/example/P.class native/libfoo.dylib
	check "macOS natives refused" fails bash "$SCRIPT" v-11 --only $p --no-build --plugins-root "$ROOT" --out "$T/out"
}

t_no_build_ignores_only_all_jar() {
	local p=quest-route-plugin
	mkdir -p "$ROOT/$p/build/libs"
	mkjar "$ROOT/$p/build/libs/$p-1.0-all.jar" com/example/P.class
	check "only -all jar is no jar" fails bash "$SCRIPT" v-12 --only $p --no-build --plugins-root "$ROOT" --out "$T/out"
}

for t in t_dry_run_lists_all_eight_with_commits t_requires_tag t_rejects_bad_tag \
	t_missing_plugin_fails t_build_produces_bundle t_sums_verify_on_fake_jars \
	t_manifest_has_commit_and_repo t_dirty_tree_refused t_nonempty_out_refused \
	t_launcher_pinned_with_crlf t_launcher_template_check t_launcher_jagexauth_and_file_lock t_real_runelite_untouched \
	t_no_build_needs_existing_jar t_shadow_jar_ignored_and_not_built t_no_build_refuses_fat_jar \
	t_no_build_refuses_eawt_jar t_no_build_refuses_macos_jar t_no_build_ignores_only_all_jar; do
	it "$t"
done

printf '\n%d passed, %d failed\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
