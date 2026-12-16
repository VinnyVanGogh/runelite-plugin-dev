#!/usr/bin/env bash
#
# Tests for scripts/build-dev-app.sh and the "RuneLite Dev.app" it builds.
# Plain shell, no bats:
#
#   tests/dev-app.test.sh
#
# Needs macOS (sips, iconutil, plutil). Nothing here touches the real HOME,
# ~/Applications, the plugins or the network: every test gets a temp HOME,
# fake plugin repos with a bare origin each, and a fake gradlew.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD_APP="$HERE/../scripts/build-dev-app.sh"
REPO="$(cd "$HERE/.." && pwd)"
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

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/dev-app-test.XXXXXX")"
	export HOME="$T/home"
	export DEV_LOADER_PLUGIN_DIR="$T/plugins"
	export FAKE_STATE="$T/fake"
	export DEV_LOADER_SHARE_DIR="$T/share"
	export DEV_LOADER_PERF_DIR="$T/.perf"
	export GIT_CONFIG_NOSYSTEM=1
	export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
	export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
	RL="$HOME/.runelite"
	mkdir -p "$RL/profiles2" "$RL/sideloaded-plugins" "$DEV_LOADER_PLUGIN_DIR" "$FAKE_STATE" "$T/origin"
	: > "$FAKE_STATE/gradle.log"
	export -f pgrep fake_gradlew gh
	export DEV_LOADER_GRADLEW=fake_gradlew
	# The app shows a loading window; never open a real one from a test.
	export -f fake_progress_java
	export DEV_LOADER_PROGRESS_JAVA=fake_progress_java
}

teardown() { rm -rf "$T"; }

# Exported bash functions shadow the real commands inside the loader's bash.
pgrep() { return 1; } # no RuneLite is running
gh() { return 0; }    # no open PRs

# Stands in for the java that runs the loading window: records the call, shows nothing.
fake_progress_java() {
	printf '%s\n' "$*" >> "$FAKE_STATE/progress.calls"
	printf '%s\n' "${DEV_LOADER_PANEL_ID:-}" >> "$FAKE_STATE/readers"
}

# Stands in for the osascript call that raises the running client's window.
fake_activate() { echo "$*" >> "$FAKE_STATE/activated"; }

# Logs every call; "run" is the client: it runs $FAKE_STATE/on-run if present.
fake_gradlew() {
	local a
	printf '%s %s\n' "$PWD" "$*" >> "$FAKE_STATE/gradle.log"
	for a in "$@"; do
		case "$a" in
		jar) mkdir -p build/libs; printf 'jar from %s\n' "$PWD" > build/libs/plugin.jar ;;
		devLoaderPrintRun) [ -f "$FAKE_STATE/host-fail" ] && return 29 ;;
		run)
			if [ -f "$FAKE_STATE/host-fail" ]; then
				cp "$HOME/.runelite/dev-loader/progress" "$FAKE_STATE/before-failure"
				printf '%s\n' "fixture host compilation error" >&2
				return 37
			fi
			[ -f "$FAKE_STATE/on-run" ] && bash "$FAKE_STATE/on-run" ;;
		esac
	done
	return 0
}

make_plugin() { # make_plugin <dir> <slug> <displayName>
	local slug=$2 name=$3 work="$DEV_LOADER_PLUGIN_DIR/$1" bare="$T/origin/$1.git"
	git init -q --bare -b main "$bare"
	git init -q -b main "$work"
	printf 'plugins { id "java" }\n' > "$work/build.gradle"
	printf "rootProject.name = '%s'\n" "$slug" > "$work/settings.gradle"
	printf 'displayName=%s\nauthor=test\n' "$name" > "$work/runelite-plugin.properties"
	printf 'build/\n' > "$work/.gitignore"
	git -C "$work" add -A
	git -C "$work" commit -q -m "initial $slug"
	git -C "$work" remote add origin "$bare"
	git -C "$work" push -q -u origin main
}

two_plugins() {
	make_plugin combat-vitals-plugin combat-vitals "Combat Vitals"
	make_plugin group-ironman-plugin group-ironman "GIM Utilities"
}

run_test() {
	CURRENT=$1
	local before=$FAILED
	setup
	"$1"
	teardown
	if [ "$FAILED" = "$before" ]; then
		printf '  ok    %s\n' "$1"
		PASSED=$((PASSED + 1))
	else
		printf '  FAIL  %s\n' "$1"
	fi
}

make_icon_png() { # make_icon_png <file>: a 20x10 PNG, deliberately not square
	printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==' |
		(base64 -D 2>/dev/null || base64 -d) > "$1"
	sips -z 10 20 "$1" >/dev/null
}

build_app() { # build_app: builds into $T/Apps, sets APP
	make_icon_png "$T/icon.png"
	bash "$BUILD_APP" --out "$T/Apps" --repo "$REPO" --icon "$T/icon.png" >"$T/build.out" 2>&1
	APP="$T/Apps/RuneLite Dev.app"
}

# -------------------------------------------------------------------- tests

test_app_bundle_structure() {
	build_app
	check "bundle built" [ -d "$APP/Contents" ]
	check "plist is valid" plutil -lint "$APP/Contents/Info.plist"
	check "bundle name" [ "$(plutil -extract CFBundleName raw "$APP/Contents/Info.plist")" = "RuneLite Dev" ]
	check "bundle id" [ "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")" = "com.vinnyvangogh.runelite-dev" ]
	local exe
	exe=$(plutil -extract CFBundleExecutable raw "$APP/Contents/Info.plist")
	check "executable named in plist exists" [ -f "$APP/Contents/MacOS/$exe" ]
	check "executable bit set" [ -x "$APP/Contents/MacOS/$exe" ]
	if command -v clang >/dev/null 2>&1; then
		# Native launcher: the JVM runs in the app's process, so the client
		# window belongs to the app, not to "java".
		check "executable is the native launcher" bash -c "file '$APP/Contents/MacOS/$exe' | grep -q Mach-O"
		check "bundle is signed (ad hoc)" codesign -v "$APP"
		check "build says native" grep -q 'native launcher' "$T/build.out"
	else
		check "no clang: executable is run.sh" cmp -s "$APP/Contents/MacOS/$exe" "$APP/Contents/Resources/run.sh"
	fi
	local run="$APP/Contents/Resources/run.sh"
	check "run.sh starts with a shebang" [ "$(head -c 11 "$run")" = '#!/bin/bash' ]
	check "run.sh parses" bash -n "$run"
	check "icon file named in plist" [ "$(plutil -extract CFBundleIconFile raw "$APP/Contents/Info.plist")" = icon ]
	check "icon present" [ -s "$APP/Contents/Resources/icon.icns" ]
	check "icon is an icns" [ "$(head -c 4 "$APP/Contents/Resources/icon.icns")" = icns ]
	check "runs the loader headless" grep -q -- '--all --fast --no-prompt --dock-name' "$run"
	check "native path asks for the command (--print-exec)" grep -q -- '--print-exec "$DEV_APP_PRINT_EXEC"' "$run"
	check "bash path becomes the client (--exec)" grep -q -- '"${LOADER\[@\]}" --exec' "$run"
	check "icon path comes from the bundle" grep -q 'Resources' "$run"
	check "logs to app.log" grep -q 'dev-loader"' "$run"
}

test_native_window_publication_and_fallback() {
	command -v clang >/dev/null 2>&1 || { printf '    (skipped: no clang)\n'; return 0; }
	if ! clang -O2 -Wall -Wextra -framework CoreFoundation -framework CoreGraphics \
			-o "$T/check-progress" "$HERE/launcher-progress.c"; then
		fail "$CURRENT: could not build the native test"
		return 1
	fi
	check "terminal writer and exec fallback" "$T/check-progress" "$T"
	if javac -d "$T" "$REPO/scripts/ProgressWindow.java" "$HERE/ExecHandoffTest.java"; then
		check "delayed exec failure reaches the waiting reader" java -ea -Djava.awt.headless=true \
			-cp "$T" ExecHandoffTest "$T/check-progress" "$T"
	else
		fail "$CURRENT: could not compile the headless handoff fixture"
	fi
	if compgen -G "$T/progress.*" >/dev/null; then fail "$CURRENT: orphaned panel temporary file"; fi
}

test_app_native_launcher_runs_loader_and_falls_back() {
	command -v clang >/dev/null 2>&1 || { printf '    (skipped: no clang)\n'; return 0; }
	two_plugins
	build_app
	local rc=0
	# Fake Gradle cannot resolve the run command here, so the loader falls back
	# to `gradlew run` itself and writes no command: the launcher just exits.
	DEV_APP_REPO="$REPO" "$APP/Contents/MacOS/runelite-dev" </dev/null >/dev/null 2>&1 || rc=$?
	check "native launcher exited cleanly" [ "$rc" = 0 ]
	check "loader ran under the native launcher" grep -q 'Launching the dev client' "$RL/dev-loader/app.log"
	check "loader was given --print-exec" grep -q 'devLoaderPrintRun' "$FAKE_STATE/gradle.log"
	check "client started once (fallback)" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 1 ]
	check "no command file left behind" bash -c "! ls '${TMPDIR:-/tmp}'/runelite-dev-exec.* 2>/dev/null | grep -q ."
}

test_app_rebuild_replaces_and_bad_icon_fails() {
	build_app
	printf 'stale\n' > "$APP/Contents/stale"
	build_app
	check "rebuild replaced the old bundle" [ ! -e "$APP/Contents/stale" ]
	local rc=0
	bash "$BUILD_APP" --out "$T/Apps2" --repo "$REPO" --icon "$T/missing.png" >/dev/null 2>&1 || rc=$?
	check "missing icon is an error" [ "$rc" != 0 ]
	check "no half-built bundle" [ ! -e "$T/Apps2/RuneLite Dev.app" ]
	rc=0
	printf 'not an image\n' > "$T/bad.png"
	bash "$BUILD_APP" --out "$T/Apps3" --repo "$REPO" --icon "$T/bad.png" >/dev/null 2>&1 || rc=$?
	check "non-image icon is an error" [ "$rc" != 0 ]
	check "no half-built bundle (bad image)" [ ! -e "$T/Apps3/RuneLite Dev.app" ]
}

test_app_launch_logs_and_runs_loader() {
	two_plugins
	build_app
	DEV_APP_REPO="$REPO" bash "$APP/Contents/Resources/run.sh" </dev/null >/dev/null 2>&1
	local log="$RL/dev-loader/app.log"
	check "app.log written" [ -s "$log" ]
	check "app.log has the launch marker" grep -q 'RuneLite Dev.app launched' "$log"
	check "app.log has loader output" grep -q 'Launching the dev client' "$log"
	check "client started once" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 1 ]
	check "all plugins picked (--all)" grep -q 'Sideloaded Combat Vitals' "$log"
	check "dock name passed to gradle" grep -q -- '-PdevLoaderDockName=RuneLite Dev' "$FAKE_STATE/gradle.log"
	check "tests skipped (--fast)" [ "$(grep -Ec ' test( |$)' "$FAKE_STATE/gradle.log")" = 0 ]
}

test_app_launch_shows_loading_window_with_the_bundle_icon() {
	two_plugins
	build_app
	# Contents/MacOS/runelite-dev is the native launcher (Mach-O) when clang is here, so
	# run what it runs: Contents/Resources/run.sh, as the launcher does, with the file the
	# loader writes the java command to. Fake Gradle cannot resolve the run command, so the
	# loader falls back to `gradlew run` without a native window observer.
	DEV_APP_PRINT_EXEC="$T/exec.cmd" DEV_APP_REPO="$REPO" bash "$APP/Contents/Resources/run.sh" </dev/null >/dev/null 2>&1
	local c
	c=$(cat "$FAKE_STATE/progress.calls" 2>/dev/null)
	check "window started once" [ "$(grep -c 'ProgressWindow.java' "$FAKE_STATE/progress.calls")" = 1 ]
	check "status ends with unobserved handoff" grep -qx 'state=handoff' "$RL/dev-loader/progress"
	check "window got the bundle icon" bash -c '[[ "$1" == *"RuneLite Dev.app/Contents/Resources/icon.icns"* ]]' _ "$c"
	check "window titled RuneLite Dev" bash -c '[[ "$1" == *"RuneLite Dev"* ]]' _ "$c"
}

test_app_reports_failed_host_after_resolution_failure() {
	two_plugins
	build_app
	: > "$FAKE_STATE/host-fail"
	local rc=0 log="$RL/dev-loader/app.log" status="$RL/dev-loader/progress"
	DEV_APP_PRINT_EXEC="$T/exec.cmd" DEV_APP_REPO="$REPO" bash "$APP/Contents/Resources/run.sh" </dev/null >/dev/null 2>&1 || rc=$?
	check "resolution and fallback both ran" grep -q 'devLoaderPrintRun' "$FAKE_STATE/gradle.log"
	check "fallback actually ran" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "no premature success" grep -qx 'state=handoff' "$FAKE_STATE/before-failure"
	local old next
	old=$(sed -n 's/^launch=//p' "$FAKE_STATE/before-failure")
	next=$(sed -n 's/^launch=//p' "$status")
	check "replacement has its own launch ID" bash -c '[ -n "$1" ] && [ -n "$2" ] && [ "$1" != "$2" ]' _ "$old" "$next"
	# The fake helper runs asynchronously after publication.
	local poll
	for ((poll = 0; poll < 30; poll++)); do
		grep -Fqx "$next" "$FAKE_STATE/readers" 2>/dev/null && break
		sleep 0.1
	done
	check "original reader" grep -Fqx "$old" "$FAKE_STATE/readers"
	check "one recipient for failure" [ "$(grep -Fxc "$next" "$FAKE_STATE/readers")" = 1 ]
	check "original Gradle status" [ "$rc" = 37 ]
	check "terminal failure" grep -qx 'state=failed' "$status"
	check "failed host and status" grep -Eq '^text=.*GIM Utilities.*37' "$status"
	check "shows current application log" grep -Fqx "log=$log" "$status"
	check "log contains this host failure" grep -Eq 'GIM Utilities.*37' "$log"
	check "writes no Java command" [ ! -s "$T/exec.cmd" ]
}

# The window is Java, which cannot read .icns: the bundle carries icon.png beside it.
test_app_bundle_has_a_png_icon_for_the_window() {
	make_icon_png "$T/icon.png"
	bash "$BUILD_APP" --out "$T/Apps" --repo "$REPO" --icon "$T/icon.png" >"$T/build.out" 2>&1
	local png="$T/Apps/RuneLite Dev.app/Contents/Resources/icon.png"
	check "icon.png present" [ -s "$png" ]
	check "icon.png is a PNG" [ "$(head -c 4 "$png" | tail -c 3)" = PNG ]
}

test_app_second_launch_with_live_pid_starts_no_second_client() {
	two_plugins
	build_app
	local exe="$APP/Contents/Resources/run.sh" first n=0 rc=0
	# The "client" blocks until released, so the first session stays live.
	printf '%s\n' \
		': > "$FAKE_STATE/started"' \
		'n=0; while [ ! -e "$FAKE_STATE/release" ] && [ "$n" -lt 300 ]; do sleep 0.1; n=$((n + 1)); done' > "$FAKE_STATE/on-run"
	export -f fake_activate
	export DEV_APP_ACTIVATE=fake_activate DEV_APP_REPO="$REPO"
	bash "$exe" </dev/null >/dev/null 2>&1 &
	first=$!
	while [ ! -e "$FAKE_STATE/started" ] && [ "$n" -lt 100 ]; do sleep 0.1; n=$((n + 1)); done
	check "first client is up" [ -e "$FAKE_STATE/started" ]
	check "lock holds a live pid" kill -0 "$(cat "$RL/dev-loader/pid")"

	bash "$exe" </dev/null >/dev/null 2>&1 || rc=$?
	check "second launch exits cleanly" [ "$rc" = 0 ]
	check "second launch brought the client forward" [ -e "$FAKE_STATE/activated" ]
	check "only one client was started" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 1 ]
	check "second launch logged why" grep -q 'already running' "$RL/dev-loader/app.log"
	check "first session still alive after the second launch" kill -0 "$first"

	: > "$FAKE_STATE/release"
	wait "$first"
	unset DEV_APP_ACTIVATE DEV_APP_REPO
	check "lock cleaned when the session ends" [ ! -e "$RL/dev-loader/pid" ]
}

test_app_stale_pid_does_not_block_launch() {
	two_plugins
	build_app
	mkdir -p "$RL/dev-loader"
	printf '99999999\n' > "$RL/dev-loader/pid"
	DEV_APP_REPO="$REPO" bash "$APP/Contents/Resources/run.sh" </dev/null >/dev/null 2>&1
	check "dead pid in the lock: client starts" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 1 ]
}

# ---------------------------------------------------------------------- run

TESTS=${ONLY:-$(declare -F | awk '{print $3}' | grep '^test_')}
for t in $TESTS; do run_test "$t"; done
printf '\n%d passed, %d failed checks\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
