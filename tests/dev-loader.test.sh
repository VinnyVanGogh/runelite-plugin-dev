#!/usr/bin/env bash
# shellcheck disable=SC2016 # single-quoted '$...' strings are scripts and file names meant literally
#
# Tests for scripts/dev-loader.sh. Plain shell, no bats needed:
#
#   tests/dev-loader.test.sh
#
# Nothing here touches the real ~/.runelite, the real plugins or the network.
# Every test gets a temp HOME, fake plugin repos with a bare "origin" each,
# and fakes on PATH for gradlew, fzf, gh, pgrep, pbcopy and staypoint.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
LOADER="$HERE/../scripts/dev-loader.sh"
REAL_HOME=$HOME # each test swaps HOME for a temp one
PASSED=0
FAILED=0
CURRENT=""

# ------------------------------------------------------------------ helpers

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }

check() { # check <description> <command...>
	local what=$1
	shift
	if "$@"; then return 0; fi
	fail "$CURRENT: $what"
}

contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }
lacks() { case "$1" in *"$2"*) printf '      unexpected: %s\n' "$2"; return 1 ;; esac; return 0; }

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/dev-loader-test.XXXXXX")"
	export HOME="$T/home"
	export DEV_LOADER_PLUGIN_DIR="$T/plugins"
	export FAKE_STATE="$T/fake"
	# Never the real /Users/Shared/RuneLite or repo .perf: absent unless a test creates it.
	export DEV_LOADER_SHARE_DIR="$T/share"
	export DEV_LOADER_PUBLISH="$HERE/../scripts/publish-runelite-share.sh"
	export DEV_LOADER_PERF_DIR="$T/.perf"
	export DEV_LOADER_PERF_SUMMARY="$HERE/../scripts/perf-summary.sh"
	export GIT_CONFIG_NOSYSTEM=1
	export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
	export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
	RL="$HOME/.runelite"
	mkdir -p "$RL/profiles2" "$RL/sideloaded-plugins" "$DEV_LOADER_PLUGIN_DIR" "$FAKE_STATE" "$T/origin"
	: > "$FAKE_STATE/gradle.log"
	make_fakes
}

teardown() { rm -rf "$T"; }

# The fakes are exported bash functions, not scripts on PATH: a function
# shadows the real command in the loader's bash, and nothing has to be
# executed out of a temp dir (some sandboxes refuse that).
pgrep() { [ -e "$FAKE_STATE/running" ]; }

# Call N prints the stdin lines matching the ERE in $FAKE_STATE/fzf.N.
fzf() {
	local n
	n=$(cat "$FAKE_STATE/fzf.count" 2>/dev/null || echo 0)
	n=$((n + 1))
	echo "$n" > "$FAKE_STATE/fzf.count"
	printf '%s\n' "$*" >> "$FAKE_STATE/fzf.args"
	[ -f "$FAKE_STATE/fzf.$n" ] || { cat >/dev/null; return 130; }
	grep -E "$(cat "$FAKE_STATE/fzf.$n")"
}

gh() {
	local f="$FAKE_STATE/gh.${PWD##*/}.open"
	case "$*" in *merged*) f="$FAKE_STATE/gh.${PWD##*/}.merged" ;; esac
	[ -f "$f" ] && cat "$f"
	return 0
}

pbcopy() { cat > "$FAKE_STATE/clipboard"; }

staypoint() { printf '\nTask %s: Fake task title\nmore detail\n' "$3"; }

# Logs every call. "jar" writes build/libs/plugin.jar; "run" snapshots the
# sideload folder and profiles while the "client" is up, then runs
# $FAKE_STATE/on-run if it exists (to simulate edits or a crash).
fake_gradlew() {
	local a p
	printf '%s %s\n' "$PWD" "$*" >> "$FAKE_STATE/gradle.log"
	# what the loading window would be showing right now
	[ -f "$HOME/.runelite/dev-loader/progress" ] && cat "$HOME/.runelite/dev-loader/progress" >> "$FAKE_STATE/progress.seen"
	for a in "$@"; do
		case "$a" in
		jar) [ -e "$FAKE_STATE/jar-kill" ] && kill -9 $$ # $$ is the loader, even in run_gradle's subshell
			[ -e "$FAKE_STATE/jar-fail" ] && [[ "$PWD" == *"$(cat "$FAKE_STATE/jar-fail")" ]] && return 1
			mkdir -p build/libs; printf 'jar from %s\n' "$PWD" > build/libs/plugin.jar ;;
		devLoaderPrintRun) # --exec's resolve step: print what `run` would start
			[ -e "$FAKE_STATE/resolve-fail" ] && return 1
			printf 'Some gradle chatter\nDEVLOADER_JAVA=%s\nDEVLOADER_WD=%s\nDEVLOADER_MAIN=net.example.FakeMain\n' "$FAKE_STATE/fake-java" "$PWD"
			printf 'DEVLOADER_CP=/a/one.jar:/b/two.jar\nDEVLOADER_JVMARG=-Xmx512m\nDEVLOADER_JVMARG=--add-exports=java.desktop/com.apple.eawt=ALL-UNNAMED\n'
			# what the init scripts passed on the command line shows up as JVM args, like the real ones do
			for p in "$@"; do case "$p" in -PdevLoaderDockName=*) printf 'DEVLOADER_JVMARG=-Xdock:name=%s\n' "${p#-PdevLoaderDockName=}" ;; esac; done # per-arg: bash 3.2 applies ${*##..} to each param
			case "$*" in *-PdevLoaderJfrFile=*) printf 'DEVLOADER_JVMARG=-XX:StartFlightRecording=filename=jfr-here\n' ;; esac
			;;
		run)
			ls "$HOME/.runelite/sideloaded-plugins" > "$FAKE_STATE/sideloaded-during-run"
			mkdir -p "$FAKE_STATE/profiles-during-run"
			cp "$HOME/.runelite/profiles2/"*.properties "$FAKE_STATE/profiles-during-run/" 2>/dev/null
			[ -f "$FAKE_STATE/on-run" ] && bash "$FAKE_STATE/on-run"
			;;
		esac
	done
	return 0
}

# Stands in for the java that runs the loading window: records its args and the status
# file it was started on. (The window itself is tests/progress-window.test.sh.)
fake_progress_java() {
	printf '%s\n' "$*" >> "$FAKE_STATE/progress.calls"
	cp "$HOME/.runelite/dev-loader/progress" "$FAKE_STATE/progress.at-start" 2>/dev/null
	return 0
}

make_fakes() {
	export -f pgrep fzf gh pbcopy staypoint fake_gradlew
	export DEV_LOADER_GRADLEW=fake_gradlew
	# --exec, --print-exec and --progress open a loading window: never a real one from a test.
	export -f fake_progress_java
	export DEV_LOADER_PROGRESS_JAVA=fake_progress_java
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

push_upstream_commit() { # push a new commit to origin/main from a second clone
	local dir=$1 c="$T/clone-$1"
	git clone -q "$T/origin/$dir.git" "$c"
	printf 'upstream\n' > "$c/UPSTREAM.md"
	git -C "$c" add UPSTREAM.md
	git -C "$c" commit -q -m "upstream change"
	git -C "$c" push -q origin main
	rm -rf "$c"
}

make_profile() { # make_profile <file name> <externalPlugins value>
	printf '#RuneLite configuration\n#Sat Nov 14 13:31:38 PST 2026\nrunelite.externalPlugins=%s\nrunelite.somethingElse=true\n' "$2" \
		> "$RL/profiles2/$1"
}

two_plugins() {
	make_plugin combat-vitals-plugin combat-vitals "Combat Vitals"
	make_plugin group-ironman-plugin group-ironman "GIM Utilities"
}

loader() {
	if [ -n "${TRACE:-}" ]; then
		bash -x "$LOADER" "$@" 2>&1 | tee -a "$TRACE"
	else
		bash "$LOADER" "$@" 2>&1
	fi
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

# -------------------------------------------------------------------- tests

fn() { # fn <loader function> <args...>: call one function of the sourced loader, in its own bash
	bash -c 'source "$1"; shift; "$@"' fn-test "$LOADER" "$@"
}

fails() { ! "$@" >/dev/null 2>&1; }

test_pure_csv_helpers() {
	check "drop one" [ "$(fn csv_without "a,b,c" "b")" = "a,c" ]
	check "drop several" [ "$(fn csv_without "a,b,c,d" "d,a")" = "b,c" ]
	check "drop to empty" [ "$(fn csv_without "b" "b")" = "" ]
	check "no prefix match" [ "$(fn csv_without "bb,b,b-x" "b")" = "bb,b-x" ]
	check "empty list" [ "$(fn csv_without "" "b")" = "" ]
	check "what was removed" [ "$(fn csv_without "a,b,c" "a,c")" = "b" ]
	check "union keeps order" [ "$(fn csv_union "x,y" "y,z")" = "x,y,z" ]
	check "union into empty" [ "$(fn csv_union "" "y")" = "y" ]
}

test_props_rewrite_one_line_and_keep_mode() {
	local f="$T/p.properties"
	printf '#c\nrunelite.externalPlugins=a,b\nother=1\n' > "$f"
	chmod 600 "$f"
	fn set_prop "$f" runelite.externalPlugins 'x\y'
	check "value rewritten literally" [ "$(fn get_prop "$f" runelite.externalPlugins)" = 'x\y' ]
	check "other lines kept" [ "$(sed -n '1p;3p' "$f" | tr '\n' ' ')" = "#c other=1 " ]
	check "mode kept" [ "$(stat -f %Lp "$f" 2>/dev/null || stat -c %a "$f")" = 600 ]
	check "missing key fails" fails fn get_prop "$f" nope
}

test_picker_choose_multi_select() {
	two_plugins
	printf '^Choose' > "$FAKE_STATE/fzf.1"
	printf 'GIM Utilities' > "$FAKE_STATE/fzf.2"
	local out args
	out=$(loader --dry-run </dev/null)
	args=$(cat "$FAKE_STATE/fzf.args")
	check "second screen is multi-select" contains "$args" "--multi"
	check "space marks" contains "$args" "space:toggle"
	check "picked GIM" contains "$out" "GIM Utilities: on main"
	check "did not pick Combat Vitals" lacks "$out" "Combat Vitals: on main"
}

test_picker_all_plugins() {
	two_plugins
	printf '^All plugins$' > "$FAKE_STATE/fzf.1"
	local out
	out=$(loader --dry-run </dev/null)
	check "picked Combat Vitals" contains "$out" "Combat Vitals: on main"
	check "picked GIM" contains "$out" "GIM Utilities: on main"
	check "only one fzf screen" [ "$(cat "$FAKE_STATE/fzf.count")" = 1 ]
}

test_plugins_flag_matches_slug_dir_and_name() {
	two_plugins
	make_plugin bank-views-plugin bank-views "Bank Views"
	local out
	out=$(loader --dry-run --plugins "gim utilities,bank-views-plugin" </dev/null)
	check "by display name" contains "$out" "GIM Utilities: on main"
	check "by directory" contains "$out" "Bank Views: on main"
	check "not the others" lacks "$out" "Combat Vitals: on main"
	out=$(loader --dry-run --plugins nope </dev/null)
	check "unknown plugin refused" contains "$out" 'no plugin matches "nope"'
}

test_dirty_or_other_branch_never_touched() {
	two_plugins
	local cv="$DEV_LOADER_PLUGIN_DIR/combat-vitals-plugin" gim="$DEV_LOADER_PLUGIN_DIR/group-ironman-plugin"
	push_upstream_commit combat-vitals-plugin
	push_upstream_commit group-ironman-plugin
	git -C "$cv" checkout -q -b feat/voice
	printf 'local edit\n' >> "$cv/build.gradle"
	local cv_head gim_upstream out
	cv_head=$(git -C "$cv" rev-parse HEAD)
	gim_upstream=$(git -C "$T/origin/group-ironman-plugin.git" rev-parse main)

	out=$(printf '\n' | loader --plugins combat-vitals,group-ironman --fast)

	check "dirty branch kept" [ "$(git -C "$cv" symbolic-ref --short HEAD)" = feat/voice ]
	check "dirty HEAD kept" [ "$(git -C "$cv" rev-parse HEAD)" = "$cv_head" ]
	check "dirty edit kept" grep -q 'local edit' "$cv/build.gradle"
	check "said it used a worktree" contains "$out" "temporary worktree"
	check "built from a worktree, not the checkout" sh -c "! grep -q '^$cv ' '$FAKE_STATE/gradle.log'"
	check "worktree build happened" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "worktree removed afterwards" [ "$(git -C "$cv" worktree list | wc -l | tr -d ' ')" = 1 ]
	check "clean main fast-forwarded" [ "$(git -C "$gim" rev-parse HEAD)" = "$gim_upstream" ]
}

test_launch_never_loads_a_plugin_twice() {
	two_plugins
	printf '\n' | loader --plugins combat-vitals,group-ironman --fast >/dev/null
	local during log
	during=$(cat "$FAKE_STATE/sideloaded-during-run")
	log=$(cat "$FAKE_STATE/gradle.log")
	check "other plugin sideloaded" contains "$during" "dev-loader--combat-vitals.jar"
	check "GIM not sideloaded" lacks "$during" "dev-loader--group-ironman.jar"
	check "client runs from GIM even when picked second" contains "$log" "group-ironman-plugin run --args=--developer-mode --sessionfile dev-loader/session"
	check "no --debug by default" lacks "$log" "--debug"
	check "--fast skips tests" lacks "$log" " test"
	check "sideloaded jar removed after exit" [ ! -e "$RL/sideloaded-plugins/dev-loader--combat-vitals.jar" ]
}

test_first_pick_launches_without_gim() {
	make_plugin combat-vitals-plugin combat-vitals "Combat Vitals"
	make_plugin questpath-plugin questpath "Quest Path"
	printf '\n' | loader --plugins questpath,combat-vitals --fast >/dev/null
	check "first pick runs the client" grep -q 'questpath-plugin run --args' "$FAKE_STATE/gradle.log"
	check "second sideloaded" contains "$(cat "$FAKE_STATE/sideloaded-during-run")" "dev-loader--combat-vitals.jar"
}

test_tests_run_without_fast() {
	two_plugins
	printf '\n' | loader --plugins combat-vitals,group-ironman >/dev/null
	check "tests ran for sideloaded plugin" grep -q 'combat-vitals-plugin test jar' "$FAKE_STATE/gradle.log"
	check "tests ran for run plugin" grep -q 'group-ironman-plugin test$' "$FAKE_STATE/gradle.log"
}

test_earlier_jars_backed_up_for_the_session() {
	two_plugins
	make_plugin questpath-plugin questpath "Quest Path"
	local side="$RL/sideloaded-plugins" out
	printf 'old cv\n' > "$side/combat-vitals.jar"
	printf 'old gim\n' > "$side/group-ironman.jar"
	printf 'old qp\n' > "$side/questpath.jar"
	out=$(printf '\n' | loader --plugins combat-vitals,group-ironman --fast)
	check "old CV jar out during run" fails grep -qx 'combat-vitals.jar' "$FAKE_STATE/sideloaded-during-run"
	check "old GIM jar out during run" fails grep -qx 'group-ironman.jar' "$FAKE_STATE/sideloaded-during-run"
	check "unpicked jar left in" grep -qx 'questpath.jar' "$FAKE_STATE/sideloaded-during-run"
	check "said it backed up" contains "$out" "Backing up combat-vitals.jar"
	check "CV jar back after exit" [ "$(cat "$side/combat-vitals.jar")" = "old cv" ]
	check "GIM jar back after exit" [ "$(cat "$side/group-ironman.jar")" = "old gim" ]
	check "jar state cleared" [ ! -s "$RL/dev-loader/stashed-jars.tsv" ]
}

test_crash_then_restore_puts_jars_back() {
	two_plugins
	printf 'old cv\n' > "$RL/sideloaded-plugins/combat-vitals.jar"
	printf '%s\n' 'kill -9 "$(cat "$HOME/.runelite/dev-loader/pid")"' > "$FAKE_STATE/on-run"
	printf '\n' | loader --plugins combat-vitals,group-ironman --fast >/dev/null
	rm -f "$FAKE_STATE/on-run"
	check "crash left old jar out" [ ! -e "$RL/sideloaded-plugins/combat-vitals.jar" ]
	check "backup holds it" sh -c "grep -qx 'old cv' '$RL/dev-loader/backups/'*/sideloaded-plugins/combat-vitals.jar"
	loader --restore </dev/null >/dev/null
	check "restore put it back" [ "$(cat "$RL/sideloaded-plugins/combat-vitals.jar")" = "old cv" ]
	check "loader jar gone" [ ! -e "$RL/sideloaded-plugins/dev-loader--combat-vitals.jar" ]
}

test_install_only_keeps_jars_and_backs_up() {
	two_plugins
	make_plugin questpath-plugin questpath "Quest Path"
	local side="$RL/sideloaded-plugins" out
	printf 'old cv\n' > "$side/combat-vitals.jar"
	printf 'other\n' > "$side/someone-else.jar"
	make_profile "Main-1.properties" "group-ironman,combat-vitals"
	cp "$RL/profiles2/Main-1.properties" "$T/main.orig"
	touch "$FAKE_STATE/running" # a client is up: install-only still runs
	out=$(loader --install-only --plugins combat-vitals,questpath,group-ironman --fast </dev/null)
	check "CV installed under its slug" grep -q 'jar from .*combat-vitals-plugin' "$side/combat-vitals.jar"
	check "QP installed" [ -f "$side/questpath.jar" ]
	check "GIM never sideloaded" [ ! -e "$side/group-ironman.jar" ]
	check "GIM not built" fails grep -q 'group-ironman-plugin' "$FAKE_STATE/gradle.log"
	check "old CV backed up" sh -c "grep -qx 'old cv' '$RL/dev-loader/backups/'*/sideloaded-plugins/combat-vitals.jar"
	check "unrelated jar untouched" [ "$(cat "$side/someone-else.jar")" = other ]
	check "no client launched" fails grep -q ' run' "$FAKE_STATE/gradle.log"
	check "profiles untouched" cmp -s "$RL/profiles2/Main-1.properties" "$T/main.orig"
	check "no manifest (jars stay)" [ ! -s "$RL/dev-loader/sideloaded.manifest" ]
	check "no lock left" [ ! -e "$RL/dev-loader/pid" ]
	check "mentions running client" contains "$out" "next time a dev client starts"
}

test_install_only_publishes_share() {
	two_plugins
	make_plugin questpath-plugin questpath "Quest Path"
	mkdir -p "$DEV_LOADER_SHARE_DIR"
	printf 'other\n' > "$RL/sideloaded-plugins/someone-else.jar"
	local out
	out=$(loader --install-only --plugins combat-vitals,questpath --fast </dev/null)
	check "CV on share" cmp -s "$RL/sideloaded-plugins/combat-vitals.jar" "$DEV_LOADER_SHARE_DIR/plugins/combat-vitals.jar"
	check "QP on share" [ -f "$DEV_LOADER_SHARE_DIR/plugins/questpath.jar" ]
	check "manifest written" grep -q ' combat-vitals.jar$' "$DEV_LOADER_SHARE_DIR/plugins/SHA256SUMS.txt"
	check "manifest verifies" sh -c "cd '$DEV_LOADER_SHARE_DIR/plugins' && shasum -a 256 -c SHA256SUMS.txt >/dev/null"
	check "unrelated jar not published" [ ! -e "$DEV_LOADER_SHARE_DIR/plugins/someone-else.jar" ]
	check "said it published" contains "$out" "Publishing jars to"
}

test_share_skipped_when_absent_or_disabled() {
	two_plugins
	local out
	out=$(loader --install-only --plugins combat-vitals --fast </dev/null)
	check "no share created" [ ! -e "$DEV_LOADER_SHARE_DIR" ]
	check "silent when absent" lacks "$out" "Publishing"
	mkdir -p "$DEV_LOADER_SHARE_DIR"
	out=$(loader --install-only --no-publish-share --plugins combat-vitals --fast </dev/null)
	check "flag skips publish" [ ! -e "$DEV_LOADER_SHARE_DIR/plugins" ]
	out=$(DEV_LOADER_PUBLISH="$T/nope.sh" loader --install-only --plugins combat-vitals --fast </dev/null)
	check "missing script only warns" contains "$out" "share not updated"
}

test_pinned_final_main_moves_to_origin_main() {
	make_plugin group-ironman-plugin group-ironman "GIM Utilities"
	local gim="$DEV_LOADER_PLUGIN_DIR/group-ironman-plugin" wt upstream
	wt="$gim/.worktrees/final-main"
	git -C "$gim" worktree add -q --detach "$wt" main
	push_upstream_commit group-ironman-plugin
	upstream=$(git -C "$T/origin/group-ironman-plugin.git" rev-parse main)
	printf '\n' | loader --plugins group-ironman --fast >/dev/null
	check "final-main moved" [ "$(git -C "$wt" rev-parse HEAD)" = "$upstream" ]
	check "client ran from final-main" grep -q "group-ironman-plugin/.worktrees/final-main run --args" "$FAKE_STATE/gradle.log"
	check "final-main still detached" fails git -C "$wt" symbolic-ref -q HEAD
}

test_manifest_cleanup_removes_only_our_jars() {
	two_plugins
	local side="$RL/sideloaded-plugins" state="$RL/dev-loader"
	mkdir -p "$state"
	printf 'foreign\n' > "$side/combat-vitals.jar"
	printf 'lookalike\n' > "$side/dev-loader--not-in-manifest.jar"
	printf 'stale\n' > "$side/dev-loader--stale.jar"
	printf 'outside\n' > "$RL/evil.jar"
	printf 'dev-loader--stale.jar\n../evil.jar\n' > "$state/sideloaded.manifest"

	local out
	out=$(printf '\n' | loader --plugins combat-vitals,group-ironman --fast)

	check "stale loader jar removed" [ ! -e "$side/dev-loader--stale.jar" ]
	check "foreign jar kept" [ -e "$side/combat-vitals.jar" ]
	check "unlisted lookalike kept" [ -e "$side/dev-loader--not-in-manifest.jar" ]
	check "path traversal ignored" [ -e "$RL/evil.jar" ]
	check "warned foreign jar duplicates a pick" contains "$out" "combat-vitals.jar"
	check "manifest gone after exit" [ ! -e "$state/sideloaded.manifest" ]
}

test_hub_copy_off_then_exact_restore() {
	two_plugins
	make_profile "Main-1.properties" "xp-goalz,group-ironman,quest-helper,combat-vitals"
	make_profile "Other-2.properties" "quest-helper"
	make_profile '$rsprofile--1.properties' "group-ironman"
	cp "$RL/profiles2/Main-1.properties" "$T/main.orig"
	cp "$RL/profiles2/Other-2.properties" "$T/other.orig"
	cp "$RL/profiles2/\$rsprofile--1.properties" "$T/rs.orig"

	printf '\n' | loader --plugins combat-vitals,group-ironman --fast >/dev/null

	check "off during run" grep -qx 'runelite.externalPlugins=xp-goalz,quest-helper' "$FAKE_STATE/profiles-during-run/Main-1.properties"
	check "other settings untouched during run" grep -qx 'runelite.somethingElse=true' "$FAKE_STATE/profiles-during-run/Main-1.properties"
	check "exact bytes restored" cmp -s "$RL/profiles2/Main-1.properties" "$T/main.orig"
	check "unrelated profile untouched" cmp -s "$RL/profiles2/Other-2.properties" "$T/other.orig"
	check "internal profile untouched" cmp -s "$RL/profiles2/\$rsprofile--1.properties" "$T/rs.orig"
	check "backup kept" sh -c "ls '$RL/dev-loader/backups/'*/Main-1.properties >/dev/null"
}

test_hub_restore_keeps_edits_made_during_session() {
	two_plugins
	make_profile "Main-1.properties" "xp-goalz,group-ironman"
	# The "client" installs another Hub plugin while it runs.
	printf '%s\n' "sed -i.bak 's/^runelite.externalPlugins=.*/runelite.externalPlugins=xp-goalz,new-one/' \"\$HOME/.runelite/profiles2/Main-1.properties\"; rm -f \"\$HOME/.runelite/profiles2/Main-1.properties.bak\"" \
		> "$FAKE_STATE/on-run"
	local out
	out=$(printf '\n' | loader --plugins group-ironman --fast)
	check "re-added ours and kept theirs" grep -qx 'runelite.externalPlugins=xp-goalz,new-one,group-ironman' "$RL/profiles2/Main-1.properties"
	check "said so" contains "$out" "changed while the client ran"
}

test_crash_then_restore() {
	two_plugins
	make_profile "Main-1.properties" "group-ironman,combat-vitals,xp-goalz"
	cp "$RL/profiles2/Main-1.properties" "$T/main.orig"
	# SIGKILL the loader mid-run: no trap gets to restore anything.
	printf '%s\n' 'kill -9 "$(cat "$HOME/.runelite/dev-loader/pid")"' > "$FAKE_STATE/on-run"
	printf '\n' | loader --plugins combat-vitals,group-ironman --fast >/dev/null
	rm -f "$FAKE_STATE/on-run"

	check "crash left Hub copy off" grep -qx 'runelite.externalPlugins=xp-goalz' "$RL/profiles2/Main-1.properties"
	check "crash left our jar" [ -e "$RL/sideloaded-plugins/dev-loader--combat-vitals.jar" ]

	local out
	out=$(loader --restore </dev/null)
	check "restore reports" contains "$out" "restored"
	check "exact bytes restored" cmp -s "$RL/profiles2/Main-1.properties" "$T/main.orig"
	check "jar removed" [ ! -e "$RL/sideloaded-plugins/dev-loader--combat-vitals.jar" ]
	check "state cleared" [ ! -s "$RL/dev-loader/hub-state.tsv" ]
	check "worktrees none left" [ "$(git -C "$DEV_LOADER_PLUGIN_DIR/combat-vitals-plugin" worktree list | wc -l | tr -d ' ')" = 1 ]
	out=$(loader --restore </dev/null)
	check "second restore is a no-op" contains "$out" "nothing to restore"
}

test_next_run_recovers_a_crashed_session() {
	two_plugins
	make_profile "Main-1.properties" "group-ironman,xp-goalz"
	cp "$RL/profiles2/Main-1.properties" "$T/main.orig"
	printf '%s\n' 'kill -9 "$(cat "$HOME/.runelite/dev-loader/pid")"' > "$FAKE_STATE/on-run"
	printf '\n' | loader --plugins group-ironman --fast >/dev/null
	rm -f "$FAKE_STATE/on-run"
	local out
	out=$(printf '\n' | loader --plugins group-ironman --fast)
	check "noticed the crash" contains "$out" "did not finish"
	check "profile back to original" cmp -s "$RL/profiles2/Main-1.properties" "$T/main.orig"
}

# RUNELITE-817: the Board's dragged sidebar order is never written, dropped,
# reordered or reset by a loader run, in the profile it edits or in any other.
test_loader_leaves_sidebar_keys_byte_identical() {
	two_plugins
	make_profile "Main-1.properties" "xp-goalz,group-ironman,quest-helper,combat-vitals"
	make_profile "Other-2.properties" "quest-helper"
	local f
	for f in Main-1.properties Other-2.properties; do
		printf 'runelite.sidebarOrder=net.runelite.client.plugins.config.Top,B\\:1\nrunelite.sidebarSide=RIGHT\nsidebarfavorites.favoritesV1={"version"\\:2,"x"\\:[1]}\nzzz.last=1\n' \
			>> "$RL/profiles2/$f"
		grep -E '^(runelite\.sidebarOrder|runelite\.sidebarSide|sidebarfavorites\.)' "$RL/profiles2/$f" > "$T/$f.sidebar.before"
	done

	printf '\n' | loader --plugins combat-vitals,group-ironman --fast >/dev/null

	for f in Main-1.properties Other-2.properties; do
		grep -E '^(runelite\.sidebarOrder|runelite\.sidebarSide|sidebarfavorites\.)' "$RL/profiles2/$f" > "$T/$f.sidebar.after"
		check "$f sidebar lines byte-identical after run" cmp -s "$T/$f.sidebar.before" "$T/$f.sidebar.after"
		check "$f sidebar lines byte-identical during run" \
			sh -c "grep -E '^(runelite\\.sidebarOrder|runelite\\.sidebarSide|sidebarfavorites\\.)' '$FAKE_STATE/profiles-during-run/$f' | cmp -s - '$T/$f.sidebar.before'"
	done
	check "set_prop refuses runelite.sidebarOrder" fails fn set_prop "$RL/profiles2/Main-1.properties" runelite.sidebarOrder x
	check "set_prop refuses runelite.sidebarSide" fails fn set_prop "$RL/profiles2/Main-1.properties" runelite.sidebarSide LEFT
	check "set_prop refuses sidebarfavorites.*" fails fn set_prop "$RL/profiles2/Main-1.properties" sidebarfavorites.favoritesV1 x
	check "refused writes changed nothing" cmp -s "$T/Main-1.properties.sidebar.before" \
		<(grep -E '^(runelite\.sidebarOrder|runelite\.sidebarSide|sidebarfavorites\.)' "$RL/profiles2/Main-1.properties")
}

test_refuses_while_runelite_runs() {
	two_plugins
	make_profile "Main-1.properties" "group-ironman"
	cp "$RL/profiles2/Main-1.properties" "$T/main.orig"
	touch "$FAKE_STATE/running"
	local out rc
	out=$(loader --plugins group-ironman --fast </dev/null)
	rc=$?
	check "non-zero exit" [ "$rc" != 0 ]
	check "says why" contains "$out" "RuneLite is running"
	check "nothing built" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "profile untouched" cmp -s "$RL/profiles2/Main-1.properties" "$T/main.orig"
	out=$(loader --restore </dev/null)
	check "restore refuses too" contains "$out" "RuneLite is running"
}

make_unmerged_fixture() {
	make_plugin group-ironman-plugin group-ironman "GIM Utilities"
	local gim="$DEV_LOADER_PLUGIN_DIR/group-ironman-plugin"
	git -C "$gim" checkout -q -b staypoint/task-abc123
	printf 'x\n' > "$gim/X.md"; git -C "$gim" add X.md; git -C "$gim" commit -q -m "feat: share drops"
	git -C "$gim" push -q -u origin staypoint/task-abc123
	git -C "$gim" checkout -q main
	git -C "$gim" checkout -q -b feature/local-only
	printf 'y\n' > "$gim/Y.md"; git -C "$gim" add Y.md; git -C "$gim" commit -q -m "wip: local idea"
	git -C "$gim" checkout -q main
	git -C "$gim" checkout -q -b squashed
	printf 'z\n' > "$gim/Z.md"; git -C "$gim" add Z.md; git -C "$gim" commit -q -m "old squashed work"
	git -C "$gim" checkout -q main
	git -C "$gim" branch -q merged-ff main
	PR_SHA=$(git -C "$gim" rev-parse staypoint/task-abc123)
	printf '7\tShare drops with the group\tstaypoint/task-abc123\t%s\tMERGEABLE\tsuccess 2\t2026-11-10T10:00:00Z\t2026-11-13T09:00:00Z\thttps://github.com/example/group-ironman-plugin/pull/7\n' \
		"$PR_SHA" > "$FAKE_STATE/gh.group-ironman-plugin.open"
	git -C "$gim" rev-parse squashed > "$FAKE_STATE/gh.group-ironman-plugin.merged"
}

test_copy_for_ai_has_every_field() {
	make_unmerged_fixture
	local out clip
	out=$(printf 'c\nq\n' | loader --plugins group-ironman --fast)
	clip=$(cat "$FAKE_STATE/clipboard")
	check "terminal warning" contains "$out" "Unmerged work"
	check "PR number" contains "$clip" "PR #7"
	check "PR title" contains "$clip" "Share drops with the group"
	check "PR branch" contains "$clip" "staypoint/task-abc123"
	check "head sha" contains "$clip" "$PR_SHA"
	check "ahead/behind" contains "$clip" "1 ahead, 0 behind"
	check "mergeable" contains "$clip" "MERGEABLE"
	check "checks" contains "$clip" "success 2"
	check "created" contains "$clip" "2026-11-10T10:00:00Z"
	check "updated" contains "$clip" "2026-11-13T09:00:00Z"
	check "staypoint ref" contains "$clip" "task-abc123"
	check "staypoint title" contains "$clip" "Fake task title"
	check "last commit subject" contains "$clip" "feat: share drops"
	check "url" contains "$clip" "https://github.com/example/group-ironman-plugin/pull/7"
	check "local branch listed" contains "$clip" "feature/local-only"
	check "local branch subject" contains "$clip" "wip: local idea"
	check "squash-merged branch hidden" lacks "$clip" "squashed"
	check "merged branch hidden" lacks "$clip" "merged-ff"
	check "PR branch not listed twice" [ "$(grep -c 'Branch `staypoint/task-abc123`' "$FAKE_STATE/clipboard")" = 0 ]
	check "ends with the ask" [ "$(tail -n 1 "$FAKE_STATE/clipboard")" = "Give me status and what each one does, and plan what to do with them." ]
	check "quit builds nothing" [ ! -s "$FAKE_STATE/gradle.log" ]
}

test_no_prompt_without_unmerged_work() {
	two_plugins
	local out
	out=$(loader --plugins group-ironman --fast </dev/null)
	check "no warning" lacks "$out" "Unmerged work"
	check "launched" grep -q 'run --args' "$FAKE_STATE/gradle.log"
}

test_no_prompt_skips_the_menu_with_stdin_closed() {
	make_unmerged_fixture
	local out
	out=$(loader --plugins group-ironman --fast --no-prompt <&-)
	check "still reports the unmerged work" contains "$out" "Unmerged work"
	check "no menu shown" lacks "$out" "[c] Copy for AI"
	check "launched" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "nothing copied" [ ! -e "$FAKE_STATE/clipboard" ]
}

test_no_prompt_ignores_stdin_that_would_quit() {
	make_unmerged_fixture
	# Without --no-prompt a 'q' here quits before building anything.
	printf 'q\n' | loader --plugins group-ironman --fast --no-prompt >/dev/null
	check "q on stdin was never read" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	printf 'q\n' | loader --plugins group-ironman --fast >/dev/null
	check "default behaviour unchanged: q still quits" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 1 ]
}

test_no_prompt_merge_menu_is_not_offered() {
	make_unmerged_fixture
	local out
	out=$(printf 'm\n' | loader --plugins group-ironman --fast --no-prompt)
	check "no merge-all ran" lacks "$out" "merge-all"
	check "launched" grep -q 'run --args' "$FAKE_STATE/gradle.log"
}

test_dock_name_reaches_gradle() {
	two_plugins
	loader --plugins group-ironman --fast --dock-name "RuneLite Dev" </dev/null >/dev/null
	check "init script passed" grep -q 'dock-name-init.gradle' "$FAKE_STATE/gradle.log"
	check "name passed as one property" grep -q -- '-PdevLoaderDockName=RuneLite Dev' "$FAKE_STATE/gradle.log"
	: > "$FAKE_STATE/gradle.log"
	loader --plugins group-ironman --fast </dev/null >/dev/null
	check "off by default" lacks "$(cat "$FAKE_STATE/gradle.log")" "DockName"
}

# A fake java: records its PID, cwd, args and what the sideload folder held,
# then runs $FAKE_STATE/on-run. A bash script, so exec keeps the PID.
make_fake_java() {
	printf '%s\n' '#!/bin/bash' \
		'echo "$$" > "$FAKE_STATE/java.pid"' \
		'pwd > "$FAKE_STATE/java.cwd"' \
		'printf "%s\n" "$@" > "$FAKE_STATE/java.args"' \
		'ls "$HOME/.runelite/sideloaded-plugins" > "$FAKE_STATE/java.sideloaded"' \
		'cp "$HOME/.runelite/dev-loader/progress" "$FAKE_STATE/java.progress" 2>/dev/null' \
		'[ -f "$FAKE_STATE/on-run" ] && bash "$FAKE_STATE/on-run"' \
		'exit 0' > "$FAKE_STATE/fake-java"
	chmod +x "$FAKE_STATE/fake-java"
}

fake_notify() { echo "$*" >> "$FAKE_STATE/notified"; }

wait_for() { # wait_for <seconds> <command...>
	local n=0 max=$(($1 * 10))
	shift
	while ! "$@" && [ "$n" -lt "$max" ]; do sleep 0.1; n=$((n + 1)); done
	"$@"
}

test_exec_client_replaces_the_loader_process() {
	two_plugins
	make_fake_java
	export -f fake_notify
	export DEV_LOADER_NOTIFY=fake_notify
	local pid rc=0
	: > "$T/icon.icns" # the loader only adds -Xdock:icon when the file exists
	bash "$LOADER" --plugins group-ironman,combat-vitals --fast --no-prompt --exec \
		--dock-name "RuneLite Dev" --dock-icon "$T/icon.icns" </dev/null >"$T/loader.out" 2>&1 &
	pid=$!
	wait "$pid" || rc=$?
	unset DEV_LOADER_NOTIFY
	check "client exited cleanly" [ "$rc" = 0 ]
	check "java ran" [ -s "$FAKE_STATE/java.pid" ]
	check "java PID is the loader's PID (exec, no child)" [ "$(cat "$FAKE_STATE/java.pid")" = "$pid" ]
	check "gradle run was never called" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 0 ]
	check "gradle was asked for the run command" grep -q 'devLoaderPrintRun' "$FAKE_STATE/gradle.log"
	check "dock init passed to the resolve step" grep -q 'dock-name-init.gradle' "$FAKE_STATE/gradle.log"
	local a="$FAKE_STATE/java.args"
	check "jvm arg kept" grep -qx -- '-Xmx512m' "$a"
	# The fake Gradle reports no -ea (as real Gradle does: it is enableAssertions,
	# not a jvm arg). RuneLite's dev main dies without it, so java must get it.
	check "java got -ea exactly once" [ "$(grep -cx -- '-ea' "$a")" = 1 ]
	check "add-exports kept" grep -qx -- '--add-exports=java.desktop/com.apple.eawt=ALL-UNNAMED' "$a"
	check "dock name present once" [ "$(grep -c -- '^-Xdock:name=RuneLite Dev$' "$a")" = 1 ]
	check "dock icon present" grep -qx -- "-Xdock:icon=$T/icon.icns" "$a"
	check "classpath passed" grep -qx -- '/a/one.jar:/b/two.jar' "$a"
	check "main class passed" grep -qx -- 'net.example.FakeMain' "$a"
	check "client args passed" grep -qx -- '--developer-mode' "$a"
	check "session file arg passed" grep -qx -- '--sessionfile' "$a"
	check "plugins sideloaded when java started" grep -q 'dev-loader--' "$FAKE_STATE/java.sideloaded"
	check "notified about the build" grep -q 'Building 2 plugins' "$FAKE_STATE/notified"
	check "notified about the start" grep -q 'Starting RuneLite Dev' "$FAKE_STATE/notified"
	# The EXIT trap died with the exec; the watcher must put everything back.
	check "watcher restored the sideload folder" wait_for 15 bash -c "! ls '$RL/sideloaded-plugins' | grep -q 'dev-loader--'"
	check "watcher cleared the lock" wait_for 15 test ! -e "$RL/dev-loader/pid"
}

test_print_exec_writes_the_command_and_starts_no_java() {
	two_plugins
	make_fake_java
	local out="$T/exec.cmd" holder rc=0
	# Stands in for the app's native launcher: the process that will run the JVM.
	sleep 300 &
	holder=$!
	DEV_LOADER_WATCH_PID=$holder bash "$LOADER" --plugins group-ironman,combat-vitals --fast --no-prompt \
		--print-exec "$out" --dock-name "RuneLite Dev" </dev/null >"$T/loader.out" 2>&1 || rc=$?
	check "loader exited 0" [ "$rc" = 0 ]
	check "java never started" [ ! -e "$FAKE_STATE/java.pid" ]
	check "gradle run was never called" [ "$(grep -c 'run --args' "$FAKE_STATE/gradle.log")" = 0 ]
	check "command file written" [ -s "$out" ]
	local a="$T/exec.args"
	tr '\0' '\n' < "$out" > "$a"
	check "entry 1 is the client log" [ "$(sed -n 1p "$a")" = "$(ls "$DEV_LOADER_PERF_DIR"/client-*.log 2>/dev/null | tail -1)" ]
	check "entry 3 is java" [ "$(sed -n 3p "$a")" = "$FAKE_STATE/fake-java" ]
	check "-ea exactly once" [ "$(grep -cx -- '-ea' "$a")" = 1 ]
	check "add-exports kept" grep -qx -- '--add-exports=java.desktop/com.apple.eawt=ALL-UNNAMED' "$a"
	check "main class passed" grep -qx -- 'net.example.FakeMain' "$a"
	check "client args passed" grep -qx -- '--developer-mode' "$a"
	check "plugins still sideloaded" bash -c "ls '$RL/sideloaded-plugins' | grep -q 'dev-loader--'"
	check "lock names the launcher, not the loader" [ "$(cat "$RL/dev-loader/pid")" = "$holder" ]
	kill "$holder" 2>/dev/null
	wait "$holder" 2>/dev/null
	check "watcher restored after the launcher exited" wait_for 15 bash -c "! ls '$RL/sideloaded-plugins' | grep -q 'dev-loader--'"
	check "watcher cleared the lock" wait_for 15 test ! -e "$RL/dev-loader/pid"
}

# ------------------------------------------------------ loading window

progress_field() { sed -n "s/^$1=//p" "$HOME/.runelite/dev-loader/progress" | tail -n 1; }
# the texts the window would have shown, in order, without repeats
progress_texts() { sed -n 's/^text=//p' "$FAKE_STATE/progress.seen" | uniq; }

test_window_started_in_exec_mode_with_status_file() {
	two_plugins
	make_fake_java
	: > "$T/icon.icns"
	loader --plugins group-ironman,combat-vitals --fast --no-prompt --exec --dock-name "RuneLite Dev" --dock-icon "$T/icon.icns" </dev/null >/dev/null
	wait_for 5 test -s "$FAKE_STATE/progress.calls"
	check "window java ran exactly once" [ "$(wc -l < "$FAKE_STATE/progress.calls" | tr -d ' ')" = 1 ]
	local c
	c=$(cat "$FAKE_STATE/progress.calls")
	check "a real window, not headless" contains "$c" "-Djava.awt.headless=false"
	check "no Dock icon of its own" contains "$c" "-Dapple.awt.UIElement=true"
	check "runs the shipped window source" contains "$c" "scripts/ProgressWindow.java"
	check "told the status file" contains "$c" "$RL/dev-loader/progress"
	check "told the icon" contains "$c" "$T/icon.icns"
	check "told the title" contains "$c" "RuneLite Dev"
	check "told the log to open" contains "$c" "$RL/dev-loader/app.log"
	check "told how long a failure stays up, then the pid to watch" bash -c '[[ "$1" =~ app\.log\ 20\ [0-9]+$ ]]' _ "$c"
	check "status file existed before the window started" grep -q '^state=' "$FAKE_STATE/progress.at-start"
	check "first line is the update step" grep -qx 'text=Updating plugins' "$FAKE_STATE/progress.at-start"
	wait_for 15 test ! -e "$RL/dev-loader/pid"
}

test_status_file_steps_in_order_and_handoff_before_exec() {
	two_plugins
	make_fake_java
	loader --plugins group-ironman,combat-vitals --fast --no-prompt --exec </dev/null >/dev/null
	local texts
	texts=$(progress_texts | tr '\n' '|')
	# The first plugin is the host: `gradlew run` builds it, so only the others get a step.
	check "build steps then start, in order" contains "$texts" "Building Combat Vitals (2 of 2)|Resolving the client's run command"
	local pcts prev=-1 p ok=1
	pcts=$(sed -n 's/^percent=//p' "$FAKE_STATE/progress.seen" | tr '\n' ' ')
	for p in $pcts; do [ "$p" -ge "$prev" ] 2>/dev/null || ok=0; prev=$p; done
	check "percent never goes backwards ($pcts)" [ "$ok" = 1 ]
	check "percent stays 0..100" [ "$prev" -le 100 ]
	# No window observer survives exec. Only publish a neutral handoff.
	check "java saw handoff, not window detection" grep -qx 'state=handoff' "$FAKE_STATE/java.progress"
	check "handoff is not a full bar" grep -qx 'percent=92' "$FAKE_STATE/java.progress"
	wait_for 15 test ! -e "$RL/dev-loader/pid"
}

# Board 2026-12-11: under the native launcher the loader exits before the JVM exists. The
# window must not close on the loader's way out: it stays on "Starting RuneLite" and
# watches the launcher (DEV_LOADER_WATCH_PID), which writes done once the client has a
# window, or failed if the JVM cannot start.
test_print_exec_keeps_the_window_open_and_watches_the_launcher() {
	two_plugins
	make_fake_java
	local out="$T/exec.cmd" holder rc=0 c
	sleep 300 &
	holder=$!
	DEV_LOADER_WATCH_PID=$holder bash "$LOADER" --plugins group-ironman,combat-vitals --fast --no-prompt \
		--print-exec "$out" --dock-name "RuneLite Dev" </dev/null >"$T/loader.out" 2>&1 || rc=$?
	check "loader exited 0" [ "$rc" = 0 ]
	check "window started once" [ "$(wc -l < "$FAKE_STATE/progress.calls" | tr -d ' ')" = 1 ]
	c=$(cat "$FAKE_STATE/progress.calls")
	check "window watches the launcher pid, not the loader" bash -c '[[ "$1" == *" '"$holder"'" ]]' _ "$c"
	check "state is NOT done: the client does not exist yet" [ "$(progress_field state)" = building ]
	check "text says Starting RuneLite" [ "$(progress_field text)" = "Starting RuneLite" ]
	check "bar is not full yet" [ "$(progress_field percent)" -lt 100 ]
	check "the loader's exit wrote no failure" lacks "$(cat "$RL/dev-loader/progress")" "state=failed"
	kill "$holder" 2>/dev/null
	wait "$holder" 2>/dev/null
	wait_for 15 test ! -e "$RL/dev-loader/pid"
}

# A failed command write uses the Gradle fallback without claiming a window.
test_print_exec_write_failure_falls_back_and_closes_the_window() {
	two_plugins
	make_fake_java
	loader --plugins group-ironman --fast --no-prompt --print-exec "$T/no-such-dir/exec.cmd" </dev/null >"$T/out" 2>&1
	check "fell back to gradle run" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "Gradle handoff stays neutral" [ "$(progress_field state)" = handoff ]
	wait_for 15 test ! -e "$RL/dev-loader/pid"
}

test_window_never_in_terminal_mode() {
	two_plugins
	make_fake_java
	loader --plugins group-ironman --fast --no-prompt </dev/null >/dev/null
	check "plain terminal run: no window" [ ! -e "$FAKE_STATE/progress.calls" ]
	check "plain terminal run: no status file" [ ! -e "$RL/dev-loader/progress" ]
	loader --dry-run --plugins group-ironman --fast --no-prompt --exec </dev/null >/dev/null
	check "dry-run --exec: no window" [ ! -e "$FAKE_STATE/progress.calls" ]
	check "dry-run --exec: no status file" [ ! -e "$RL/dev-loader/progress" ]
}

test_progress_flag_gives_window_without_exec() {
	two_plugins
	loader --plugins group-ironman --fast --no-prompt --progress </dev/null >/dev/null
	wait_for 5 test -s "$FAKE_STATE/progress.calls"
	check "window started" [ -s "$FAKE_STATE/progress.calls" ]
	check "client still started by gradle run" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "window handed off to Gradle" grep -qx 'state=handoff' "$RL/dev-loader/progress"
	check "never claimed detection" lacks "$(cat "$FAKE_STATE/progress.seen")" "state=done"
}

test_build_failure_shows_failing_plugin_and_log() {
	two_plugins
	make_fake_java
	# the second plugin: the first is the host and is never built as a jar
	printf 'combat-vitals-plugin' > "$FAKE_STATE/jar-fail"
	local rc=0
	loader --plugins group-ironman,combat-vitals --fast --no-prompt --exec </dev/null >"$T/out" 2>&1 || rc=$?
	check "loader failed" [ "$rc" != 0 ]
	check "java never started" [ ! -e "$FAKE_STATE/java.pid" ]
	check "window was started" [ -s "$FAKE_STATE/progress.calls" ]
	check "state=failed" [ "$(progress_field state)" = failed ]
	check "names the failing plugin" contains "$(progress_field text)" "Combat Vitals"
	check "points at the app log" [ "$(progress_field log)" = "$RL/dev-loader/app.log" ]
	check "fresh terminal log names this failure" grep -q "Combat Vitals: build failed" "$(progress_field log)"
	check "terminal gets the log path" contains "$(cat "$T/out")" "dev-loader: log: $RL/dev-loader/app.log"
}

test_terminal_failure_keeps_prior_log_intact() {
	two_plugins
	local dir="$RL/dev-loader" rc=0
	mkdir -p "$dir"
	printf '%s\n' "previous app session" > "$dir/app.log"
	printf 'combat-vitals-plugin' > "$FAKE_STATE/jar-fail"
	loader --plugins group-ironman,combat-vitals --fast --no-prompt --progress </dev/null >"$T/out" 2>&1 || rc=$?
	check "failed" [ "$rc" != 0 ]
	check "old log untouched" grep -qx 'previous app session' "$dir/app.log"
	check "fresh error visible from window" grep -q 'Combat Vitals: build failed' "$(progress_field log)"
	check "window and status agree" grep -Fq "$(progress_field log)" "$FAKE_STATE/progress.calls"
}

test_progress_handoff_transfers_failure_exactly_once() {
	# The original reader can exit between its last handoff read and
	# observing failure. Model that gap, a dead PID and a recycled PID.
	local old
	for old in delayed dead reused; do
		check "one failure owner with $old helper" bash -c '
			source "$1"; mode=$2
			mkdir -p "$STATE_DIR"; PROGRESS=1
			progress_java() { printf dummy; }
			progress_show() {
				printf "%s|%s\n" "${PROGRESS_ID:-}" "$PROGRESS_LOG" >> "$FAKE_STATE/list.$mode"
				PROGRESS_PID=12345678; PROGRESS_STARTED=original
			}
			kill() {
				if [ "$1" != -0 ]; then echo unexpected > "$FAKE_STATE/signal"; return 1; fi
				[ "$mode" != dead ]
			}
			ps() { [ "$mode" = delayed ] && echo original || echo different; }
			progress_start; progress_handoff
			before=$(sed -n "s/^launch=//p" "$PROGRESS_FILE")
			progress_fail "build failure $mode" handoff
			after=$(sed -n "s/^launch=//p" "$PROGRESS_FILE")
			[ -n "$before" ] && [ -n "$after" ] && [ "$before" != "$after" ] || exit 1
			[ "$(grep -Fxc "$after|$PROGRESS_LOG" "$FAKE_STATE/list.$mode")" = 1 ] || exit 1
			[ "$(wc -l < "$FAKE_STATE/list.$mode")" -eq 2 ] && [ ! -e "$FAKE_STATE/signal" ]
		' _ "$LOADER" "$old"
	done
}

test_progress_reaps_both_handoff_helpers() {
	local changed
	for changed in neither old new unknown; do
		check "deadline checks both panel identities ($changed)" bash -c '
			source "$1"; changed=$2
			mkdir -p "$STATE_DIR"; PROGRESS=1; calls=0
			progress_java() { printf dummy; }
			progress_show() {
				calls=$((calls + 1))
				PROGRESS_PID=$((80000000 + calls))
				PROGRESS_STARTED="start-$PROGRESS_PID"
				[ "$changed" != unknown ] || PROGRESS_STARTED=""
				printf "%s\n" "$PROGRESS_ID" >> "$FAKE_STATE/owners"
			}
			ps() {
				case "$changed/$2" in
					old/80000001|new/80000002) echo recycled ;;
					*) echo "start-$2" ;;
				esac
			}
			# Model a stuck reader and run its detached deadline synchronously.
			kill() { printf "%s\n" "$1" >> "$FAKE_STATE/signals"; }
			sleep() { :; }
			disown() { wait "$1"; }
			: > "$FAKE_STATE/signals"; : > "$FAKE_STATE/owners"
			progress_start; progress_handoff
			progress_fail "late failure" handoff
			[ "$calls" -eq 2 ] || exit 1
			id=$(sed -n "s/^launch=//p" "$PROGRESS_FILE")
			[ "$(grep -Fxc "$id" "$FAKE_STATE/owners")" = 1 ] || exit 1
			[ "$id" = "$(tail -1 "$FAKE_STATE/owners")" ] || exit 1
			case "$changed" in
				neither) printf "80000001\n80000002\n" ;;
				old) echo 80000002 ;;
				new) echo 80000001 ;;
				unknown) : ;;
			esac | diff -u - "$FAKE_STATE/signals"
		' _ "$LOADER" "$changed"
	done
}

test_progress_retry_uses_a_new_launch_and_log() {
	check "retry and recycled terminal PID cannot reuse state or log" bash -c '
		source "$1"; mkdir -p "$STATE_DIR"; PROGRESS=1
		progress_java() { printf dummy; }
		progress_show() { :; }
		printf "older app" > "$PROGRESS_LOG"
		printf "older pid" > "$STATE_DIR/launch-$$.log"
		progress_start; first=$PROGRESS_LOG
		progress_fail "first failure"
		id=$(sed -n "s/^launch=//p" "$PROGRESS_FILE")
		progress_start
		[ -n "$id" ] && ! grep -Fxq "launch=$id" "$PROGRESS_FILE" || exit 1
		progress_fail "second failure"
		[ "$first" != "$PROGRESS_LOG" ] && grep -q "first failure" "$first" &&
			grep -q "second failure" "$PROGRESS_LOG" &&
			grep -q "older pid" "$STATE_DIR/launch-$$.log" && grep -q "older app" "$STATE_DIR/app.log"
	' _ "$LOADER"
}

test_progress_timer_requires_the_original_process() {
	check "only match a confirmed PID and start time" bash -c '
		source "$1"
		ps() { printf "%s\n" "original start"; }
		progress_same_process 12345 "original start" || exit 1
		if progress_same_process 12345 "another start" || progress_same_process 0 "original start"; then exit 1; fi
		ps() { return 1; }
		if progress_same_process 12345 "" || progress_same_process 12345 "original start"; then exit 1; fi
	' _ "$LOADER"
}

test_progress_and_native_handoff_are_in_help() {
	local help
	help=$(loader --help)
	check "loading window option" contains "$help" "--progress"
	check "native launcher option" contains "$help" "--print-exec FILE"
	check "no implementation in help" lacks "$help" "set -uo pipefail"
}

# Accept a single, newline-terminated positive PID only. Never pass file
# contents to a shell, or signal a process to clean up a failed test.
read_progress_pid() {
	local file=$1 pid
	[ -f "$file" ] && IFS= read -r pid < "$file" || return 1
	[[ $pid =~ ^[1-9][0-9]{0,8}$ ]] || return 1
	[ "$(wc -c < "$file")" -eq "$((${#pid} + 1))" ] || return 1
	[ "$pid" -gt 1 ] && [ "$pid" != "$$" ] && [ "$pid" != "$PPID" ] || return 1
	printf '%s\n' "$pid"
}

test_progress_pid_is_only_data() {
	local file="$FAKE_STATE/progress.pid" value
	if read_progress_pid "$file"; then fail "accepted missing PID"; fi
	for value in '' 0 1 -1 02 "$$" "$PPID" 2147483648 '2; echo 3' "5' || :" $'42\n46' $'42\n'; do
		printf '%s\n' "$value" > "$file"
		if read_progress_pid "$file"; then fail "accepted invalid PID"; fi
	done
	printf '12345678\n' > "$file"
	check "valid helper id" [ "$(read_progress_pid "$file")" = 12345678 ]
}

progress_helper_gone() { ! kill -0 "$1" 2>/dev/null; }

# A stuck window records its PID then becomes sleep. It expires on its
# own even when the loader is broken, well after the assertion deadline.
fake_progress_java_hangs() {
	printf '%s\n' "$*" >> "$FAKE_STATE/progress.calls"
	bash -c 'echo $PPID' > "$FAKE_STATE/progress.pid"
	exec sleep 40
}

# Board 2026-12-11: the failure window closes itself (20s; here 1s), and the loader
# leaves no window process behind even if it never closes itself. Same under --print-exec.
test_print_exec_failure_shows_failed_then_the_window_is_gone() {
	two_plugins
	make_fake_java
	printf 'combat-vitals-plugin' > "$FAKE_STATE/jar-fail"
	export -f fake_progress_java_hangs
	export DEV_LOADER_PROGRESS_JAVA=fake_progress_java_hangs
	export DEV_LOADER_PROGRESS_FAIL_CLOSE=1
	local rc=0 pid
	loader --plugins group-ironman,combat-vitals --fast --no-prompt --print-exec "$T/exec.cmd" </dev/null >"$T/out" 2>&1 || rc=$?
	unset DEV_LOADER_PROGRESS_FAIL_CLOSE
	pid=$(read_progress_pid "$FAKE_STATE/progress.pid") || {
		fail "$CURRENT: missing or invalid window PID"
		return 1
	}
	check "loader failed" [ "$rc" != 0 ]
	check "no command was written" [ ! -s "$T/exec.cmd" ]
	check "window shows failed with the plugin" bash -c '[ "$(sed -n "s/^state=//p" "$1")" = failed ] && grep -q "Combat Vitals" "$1"' _ "$RL/dev-loader/progress"
	check "window told the fail-close seconds" bash -c '[[ "$(cat "$1")" =~ \ 1\ [0-9]+$ ]]' _ "$FAKE_STATE/progress.calls"
	check "window process is up right after the failure" kill -0 "$pid"
	check "window process is gone after the deadline (no window left behind)" wait_for 20 progress_helper_gone "$pid"
	return 0
}

# Two non-polling readers: the first cannot see the ownership transfer.
# Only the real loader timer signals these short-lived test children.
test_late_failure_retires_two_stalled_readers() {
	local first second
	bash -c '
		source "$1"
		stalled_reader() { exec sleep 45; }
		PROGRESS=1
		PROGRESS_FAIL_CLOSE=1
		DEV_LOADER_PROGRESS_JAVA=stalled_reader
		progress_start
		printf "%s\n" "$PROGRESS_PID" > "$FAKE_STATE/first.pid"
		progress_handoff
		progress_fail "late failure" handoff
		printf "%s\n" "$PROGRESS_PID" > "$FAKE_STATE/second.pid"
	' _ "$LOADER" >/dev/null 2>&1
	first=$(read_progress_pid "$FAKE_STATE/first.pid") || { fail "invalid first reader"; return 1; }
	second=$(read_progress_pid "$FAKE_STATE/second.pid") || { fail "invalid replacement reader"; return 1; }
	check "distinct test readers" [ "$first" != "$second" ]
	check "first stalled reader is alive" kill -0 "$first"
	check "second stalled reader is alive" kill -0 "$second"
	check "original retired by deadline" wait_for 15 progress_helper_gone "$first"
	check "replacement retired by deadline" wait_for 5 progress_helper_gone "$second"
}

# The loader dying without a word (SIGKILL: no trap runs, nothing says failed). The window
# is given the loader's pid, and a window like the real one closes when that pid is gone.
fake_progress_java_watching() {
	printf '%s\n' "$*" >> "$FAKE_STATE/progress.calls"
	local watch=${*##* }
	( while kill -0 "$watch" 2>/dev/null; do sleep 0.1; done; echo "closed: $watch" > "$FAKE_STATE/progress.closed" ) >/dev/null 2>&1 &
}

test_loader_killed_silently_leaves_no_window_process() {
	two_plugins
	make_fake_java
	: > "$FAKE_STATE/jar-kill" # the fake build step kills the loader with SIGKILL
	export -f fake_progress_java_watching
	export DEV_LOADER_PROGRESS_JAVA=fake_progress_java_watching
	local rc=0
	loader --plugins group-ironman,combat-vitals --fast --no-prompt --print-exec "$T/exec.cmd" </dev/null >"$T/out" 2>&1 || rc=$?
	check "loader was killed" [ "$rc" != 0 ]
	check "it never wrote failed (nobody said anything)" bash -c '! grep -qx "state=failed" "$1"' _ "$RL/dev-loader/progress"
	check "window was started" [ -s "$FAKE_STATE/progress.calls" ]
	check "window noticed the watched process is gone" wait_for 10 test -s "$FAKE_STATE/progress.closed"
}

test_progress_skips_stale_or_unwritable_start() {
	local f="$RL/dev-loader/progress" out
	mkdir -p "$RL/dev-loader"
	printf 'state=done\n' > "$f"
	out=$(bash -c '
		source "$1"
		PROGRESS=1
		mv() { echo reject >>"$FAKE_STATE/rejected"; return 1; }
		progress_start
		[ "$PROGRESS_ON" = 0 ] && [ -z "$PROGRESS_PID" ]
	' _ "$LOADER" 2>&1) || fail "$CURRENT: started a window on stale done"
	check "bounded replacement attempts" [ "$(wc -l < "$FAKE_STATE/rejected")" -eq 3 ]
	check "publication warning" contains "$out" "progress"
	check "no window launched" [ ! -e "$FAKE_STATE/progress.calls" ]
	if compgen -G "$f.*" >/dev/null; then fail "$CURRENT: leaked temporary file"; fi
	mkdir "$T/directory"
	check "directory is not a valid status file" env DEV_LOADER_PROGRESS_FILE="$T/directory" bash -c '
		source "$1"; PROGRESS=1; progress_start
		[ "$PROGRESS_ON" = 0 ] && [ -z "$PROGRESS_PID" ]
	' _ "$LOADER"
	check "nothing moved into directory" [ -z "$(ls -A "$T/directory")" ]
}

test_progress_retries_terminal_and_preserves_siblings() {
	local f="$RL/dev-loader/progress"
	mkdir -p "$RL/dev-loader"
	printf 'state=building\n' > "$f"
	printf 'keep\n' > "$f.tmp"
	check "retry publishes failure" bash -c '
		source "$1"
		PROGRESS_ON=1
		mv() {
			if [ ! -e "$FAKE_STATE/rejected" ]; then touch "$FAKE_STATE/rejected"; return 1; fi
			command mv "$@"
		}
		progress_fail "plugin failed"
	' _ "$LOADER"
	check "failure delivered" [ "$(progress_field state)" = failed ]
	check "unrelated file untouched" grep -qx keep "$f.tmp"
	check "missing directory reported" env DEV_LOADER_PROGRESS_FILE="$T/missing/progress" bash -c '
		source "$1"; PROGRESS_ON=1
		! progress_set failed 100 "missing"
	' _ "$LOADER"
}

test_progress_cancel_and_quit_are_not_failure() {
	make_unmerged_fixture
	local out
	out=$(loader --progress --fast </dev/null) || fail "$CURRENT: picker cancellation failed"
	check "picker dismissed" [ "$(progress_field state)" = cancelled ]
	check "no picker failure log" lacks "$out" "dev-loader: log:"
	out=$(printf 'q\n' | loader --plugins group-ironman --progress --fast) || fail "$CURRENT: quit failed"
	check "explicit quit dismissed" [ "$(progress_field state)" = cancelled ]
	check "no quit failure log" lacks "$out" "dev-loader: log:"
	check "no build" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "no delayed signal scheduled" bash -c '
		source "$1"; PROGRESS_ON=1; PROGRESS_PID=12345678; PROGRESS_STARTED=fixture
		progress_fail() { touch "$FAKE_STATE/scheduled"; }
		trap on_exit EXIT; exit 0
	' _ "$LOADER"
	check "no failure timer" [ ! -e "$FAKE_STATE/scheduled" ]
}

test_progress_text_cannot_inject_lines() {
	local f="$T/status"
	# a plugin name is shown in the text: newlines in it must not add keys
	DEV_LOADER_APP_LOG=$'demo\nlaunch=wrong' DEV_LOADER_PROGRESS_FILE="$f" bash -c 'source "$1"; PROGRESS_ON=1; PROGRESS_ID=fixture; progress_set building 5 "$2"' x "$LOADER" $'Evil\nstate=done\r\nlog=/etc/passwd'
	check "exactly one line per status field" [ "$(wc -l < "$f" | tr -d ' ')" = 5 ]
	check "launch ID stayed intact" [ "$(sed -n 's/^launch=//p' "$f")" = fixture ]
	check "state stayed building" [ "$(sed -n 's/^state=//p' "$f")" = building ]
	check "log was not overridden" [ "$(sed -n 's/^log=//p' "$f")" != /etc/passwd ]
	check "the name is still shown, on one line" grep -qx 'text=Evil state=done  log=/etc/passwd' "$f"
}

test_exec_without_flag_keeps_gradle_run() {
	two_plugins
	make_fake_java
	loader --plugins group-ironman --fast --no-prompt </dev/null >/dev/null
	check "by-hand path runs gradle run" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "no resolve step" [ "$(grep -c devLoaderPrintRun "$FAKE_STATE/gradle.log")" = 0 ]
	check "java never started" [ ! -e "$FAKE_STATE/java.pid" ]
}

test_exec_falls_back_to_gradle_run_when_resolve_fails() {
	two_plugins
	make_fake_java
	: > "$FAKE_STATE/resolve-fail"
	local out
	out=$(loader --plugins group-ironman --fast --no-prompt --exec </dev/null)
	check "warned" contains "$out" "could not resolve the run command"
	check "fell back to gradle run" grep -q 'run --args' "$FAKE_STATE/gradle.log"
	check "java never started" [ ! -e "$FAKE_STATE/java.pid" ]
	check "normal cleanup ran" [ ! -e "$RL/dev-loader/pid" ]
	check "sideload folder restored by the normal path" bash -c "! ls '$RL/sideloaded-plugins' | grep -q 'dev-loader--'"
}

test_exec_keeps_jfr_args() {
	two_plugins
	make_fake_java
	loader --plugins group-ironman --fast --no-prompt --exec </dev/null >/dev/null
	check "jfr init passed to the resolve step" grep -q 'jfr-init.gradle' "$FAKE_STATE/gradle.log"
	if grep -q 'jfr-init.gradle' "$FAKE_STATE/gradle.log"; then
		check "jfr flags reach java" grep -q 'StartFlightRecording' "$FAKE_STATE/java.args"
	fi
	wait_for 15 test ! -e "$RL/dev-loader/pid"
}

snapshot() { # every file under $T except the fakes' own bookkeeping, with checksums
	(cd "$T" && find . -path ./fake -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done)
}

test_dry_run_changes_nothing() {
	make_unmerged_fixture
	make_plugin combat-vitals-plugin combat-vitals "Combat Vitals"
	push_upstream_commit combat-vitals-plugin
	git -C "$DEV_LOADER_PLUGIN_DIR/combat-vitals-plugin" fetch -q origin
	printf 'dirty\n' >> "$DEV_LOADER_PLUGIN_DIR/group-ironman-plugin/build.gradle"
	make_profile "Main-1.properties" "group-ironman,combat-vitals"
	mkdir -p "$RL/dev-loader"
	printf 'old\n' > "$RL/sideloaded-plugins/dev-loader--old.jar"
	printf 'dev-loader--old.jar\n' > "$RL/dev-loader/sideloaded.manifest"
	local before after out
	before=$(snapshot)
	out=$(loader --dry-run --plugins combat-vitals,group-ironman)
	after=$(snapshot)
	check "no file changed" [ "$before" = "$after" ]
	check "printed steps" contains "$out" "[dry-run]"
	check "would sideload" contains "$out" "dev-loader--combat-vitals.jar"
	check "would turn Hub copy off" contains "$out" "Main-1.properties"
	check "would launch" contains "$out" "--developer-mode"
	check "dry-run omits --debug by default" lacks "$out" "--debug"
	check "dry-run prints client log" contains "$out" "Client log: $DEV_LOADER_PERF_DIR/client-"
	check "dry-run prints redirect step" contains "$out" "redirect client stdout/stderr"
	check "dry-run prints prune step" contains "$out" "prune $DEV_LOADER_PERF_DIR"
	check "printed the report" contains "$out" "PR #7"
	check "nothing ran gradle" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "no clipboard" [ ! -e "$FAKE_STATE/clipboard" ]
	check "no perf dir created" [ ! -e "$DEV_LOADER_PERF_DIR" ]
	check "dry-run mentions JFR" contains "$out" "jfr-init.gradle"
}

test_perf_jfr_enabled_by_default_and_summarizes_on_exit() {
	two_plugins
	local fixture="$HERE/fixtures/sample-session.jfr"
	# Have the fake client copy the recorded fixture to the -PdevLoaderJfrFile path.
	printf '%s\n' \
		'jfr_out=$(grep -oE -- "-PdevLoaderJfrFile=[^ ]+" "$FAKE_STATE/gradle.log" | tail -n 1 | cut -d= -f2-)' \
		"cp '$fixture' \"\$jfr_out\"" > "$FAKE_STATE/on-run"
	local out log
	out=$(printf '\n' | loader --all --fast)
	log=$(cat "$FAKE_STATE/gradle.log")
	check "passes jfr init script" contains "$log" "--init-script"
	check "init script path" contains "$log" "scripts/perf/jfr-init.gradle"
	check "passes jfr output file in .perf" contains "$log" "-PdevLoaderJfrFile=$DEV_LOADER_PERF_DIR/session-"
	check "summary printed on exit" contains "$out" "=== Dev Loader Perf Summary ==="
	check "summary includes combatvitals" contains "$out" "com.vinnyvangogh.combatvitals"
	check "summary includes gim" contains "$out" "com.vinnyvangogh.gim"
	check "summary includes other code" contains "$out" "other (RuneLite/game/3p)"
	check "summary includes EDT stalls" contains "$out" "EDT stalls (>100 ms):"
}

test_no_perf_flag_disables_jfr() {
	two_plugins
	local out log
	out=$(printf '\n' | loader --plugins group-ironman --fast --no-perf)
	log=$(cat "$FAKE_STATE/gradle.log")
	check "no init script passed" lacks "$log" "--init-script"
	check "no jfr file passed" lacks "$log" "devLoaderJfrFile"
	check "no jfr file created" fails sh -c "ls '$DEV_LOADER_PERF_DIR'/session-*.jfr >/dev/null 2>&1"
	check "client log still printed" contains "$out" "Client log: $DEV_LOADER_PERF_DIR/client-"
	check "client log file created" sh -c "ls '$DEV_LOADER_PERF_DIR'/client-*.log >/dev/null 2>&1"
	check "no perf summary printed" lacks "$out" "Dev Loader Perf Summary"
}

test_perf_live_passes_repo_and_cleans_up() {
	two_plugins
	printf '%s\n' \
		'repo=$(grep -oE -- "-PdevLoaderJfrRepo=[^ ]+" "$FAKE_STATE/gradle.log" | tail -n 1 | cut -d= -f2-)' \
		'printf "%s" "$repo" > "$FAKE_STATE/jfr-repo-path"' \
		'[ -d "$repo" ] && touch "$FAKE_STATE/jfr-repo-existed"' > "$FAKE_STATE/on-run"
	local log repo
	printf '\n' | DEV_LOADER_PERF_LIVE_INTERVAL=60 loader --plugins group-ironman --fast --perf-live >/dev/null
	log=$(cat "$FAKE_STATE/gradle.log")
	repo=$(cat "$FAKE_STATE/jfr-repo-path" 2>/dev/null || true)
	check "passes jfr repo property" contains "$log" "-PdevLoaderJfrRepo="
	check "temp jfr repo existed during run" [ -e "$FAKE_STATE/jfr-repo-existed" ]
	check "temp jfr repo cleaned up on exit" [ ! -d "$repo" ]
}

test_perf_summary_command_reads_latest_and_explicit_file() {
	local fixture="$HERE/fixtures/sample-session.jfr"
	mkdir -p "$DEV_LOADER_PERF_DIR"
	cp "$fixture" "$DEV_LOADER_PERF_DIR/session-20261209-100000.jfr"
	touch "$FAKE_STATE/running" # --perf-summary works even while RuneLite is open
	local out
	out=$(loader --perf-summary </dev/null)
	check "summarized latest recording" contains "$out" "session-20261209-100000.jfr"
	check "printed combatvitals" contains "$out" "com.vinnyvangogh.combatvitals"
	out=$(loader --perf-summary "$fixture" </dev/null)
	check "summarized explicit recording" contains "$out" "sample-session.jfr"
}

test_missing_jfr_warns_and_still_launches() {
	two_plugins
	local out log
	out=$(printf '\n' | DEV_LOADER_JFR=/nonexistent/jfr loader --plugins group-ironman --fast)
	log=$(cat "$FAKE_STATE/gradle.log")
	check "warns jfr unavailable" contains "$out" "Java Flight Recorder (jfr) is not available"
	check "still launches client" contains "$log" "group-ironman-plugin run --args"
	check "omits init script when jfr missing" lacks "$log" "--init-script"
}

test_debug_flag_off_by_default_and_enabled_by_flag() {
	two_plugins
	local log out
	printf '\n' | loader --plugins group-ironman --fast >/dev/null
	log=$(cat "$FAKE_STATE/gradle.log")
	check "default keeps --developer-mode" contains "$log" "--args=--developer-mode --sessionfile dev-loader/session"
	check "default has no --debug" lacks "$log" "--debug"

	: > "$FAKE_STATE/gradle.log"
	printf '\n' | loader --plugins group-ironman --fast --debug >/dev/null
	log=$(cat "$FAKE_STATE/gradle.log")
	check "--debug flag passes --debug" contains "$log" "--args=--developer-mode --debug --sessionfile dev-loader/session"

	out=$(loader --dry-run --plugins group-ironman --debug </dev/null)
	check "dry-run --debug shows --debug" contains "$out" "--developer-mode --debug"
}

test_client_log_matches_session_and_hides_flood() {
	two_plugins
	local fixture="$HERE/fixtures/sample-session.jfr"
	printf '%s\n' \
		'echo "CLIENT_STDOUT_DEBUG_FLOOD_LINE"' \
		'echo "CLIENT_STDERR_DEBUG_FLOOD_LINE" >&2' \
		'jfr_out=$(grep -oE -- "-PdevLoaderJfrFile=[^ ]+" "$FAKE_STATE/gradle.log" | tail -n 1 | cut -d= -f2-)' \
		"cp '$fixture' \"\$jfr_out\"" > "$FAKE_STATE/on-run"
	local out log jfr_path log_path jfr_stamp log_stamp log_body
	out=$(printf '\n' | loader --plugins group-ironman --fast)
	log=$(cat "$FAKE_STATE/gradle.log")
	jfr_path=$(printf '%s\n' "$log" | grep -oE -- '-PdevLoaderJfrFile=[^ ]+' | tail -n 1 | cut -d= -f2-)
	log_path=$(printf '%s\n' "$out" | sed -n 's/^Client log: //p' | head -n 1)
	jfr_stamp=${jfr_path##*/session-}
	jfr_stamp=${jfr_stamp%.jfr}
	log_stamp=${log_path##*/client-}
	log_stamp=${log_stamp%.log}

	check "printed Client log line" [ -n "$log_path" ]
	check "client log file exists" [ -f "$log_path" ]
	check "log stamp matches jfr stamp" [ -n "$jfr_stamp" ] && [ "$log_stamp" = "$jfr_stamp" ]
	check "terminal hides client stdout" lacks "$out" "CLIENT_STDOUT_DEBUG_FLOOD_LINE"
	check "terminal hides client stderr" lacks "$out" "CLIENT_STDERR_DEBUG_FLOOD_LINE"
	check "terminal still shows perf summary" contains "$out" "=== Dev Loader Perf Summary ==="
	log_body=$(cat "$log_path")
	check "client log captured stdout" contains "$log_body" "CLIENT_STDOUT_DEBUG_FLOOD_LINE"
	check "client log captured stderr" contains "$log_body" "CLIENT_STDERR_DEBUG_FLOOD_LINE"
}

test_perf_prunes_jfr_and_client_logs_to_newest_10() {
	two_plugins
	local fixture="$HERE/fixtures/sample-session.jfr"
	mkdir -p "$DEV_LOADER_PERF_DIR"
	local i
	for i in 01 02 03 04 05 06 07 08 09 10 11 12 13; do
		printf 'jfr-%s\n' "$i" > "$DEV_LOADER_PERF_DIR/session-20261201-0000${i}.jfr"
		printf 'log-%s\n' "$i" > "$DEV_LOADER_PERF_DIR/client-20261201-0000${i}.log"
		touch -t "2026120100${i}.00" "$DEV_LOADER_PERF_DIR/session-20261201-0000${i}.jfr"
		touch -t "2026120100${i}.00" "$DEV_LOADER_PERF_DIR/client-20261201-0000${i}.log"
	done
	printf 'keep me\n' > "$DEV_LOADER_PERF_DIR/notes.txt"

	# --dry-run must not delete any existing files.
	loader --dry-run --plugins group-ironman --fast >/dev/null </dev/null
	check "dry-run keeps all 13 jfr" [ "$(find "$DEV_LOADER_PERF_DIR" -maxdepth 1 -name 'session-*.jfr' | wc -l | tr -d ' ')" = 13 ]
	check "dry-run keeps all 13 logs" [ "$(find "$DEV_LOADER_PERF_DIR" -maxdepth 1 -name 'client-*.log' | wc -l | tr -d ' ')" = 13 ]

	# Real run that writes both a new session .jfr and client .log keeps newest 10 of each.
	printf '%s\n' \
		'jfr_out=$(grep -oE -- "-PdevLoaderJfrFile=[^ ]+" "$FAKE_STATE/gradle.log" | tail -n 1 | cut -d= -f2-)' \
		"cp '$fixture' \"\$jfr_out\"" > "$FAKE_STATE/on-run"
	printf '\n' | loader --plugins group-ironman --fast >/dev/null

	check "kept newest 10 jfr files" [ "$(find "$DEV_LOADER_PERF_DIR" -maxdepth 1 -name 'session-*.jfr' | wc -l | tr -d ' ')" = 10 ]
	check "oldest jfr deleted (01)" [ ! -e "$DEV_LOADER_PERF_DIR/session-20261201-000001.jfr" ]
	check "oldest jfr deleted (04)" [ ! -e "$DEV_LOADER_PERF_DIR/session-20261201-000004.jfr" ]
	check "newer jfr kept (05)" [ -e "$DEV_LOADER_PERF_DIR/session-20261201-000005.jfr" ]
	check "newest old jfr kept (13)" [ -e "$DEV_LOADER_PERF_DIR/session-20261201-000013.jfr" ]

	check "kept newest 10 client logs" [ "$(find "$DEV_LOADER_PERF_DIR" -maxdepth 1 -name 'client-*.log' | wc -l | tr -d ' ')" = 10 ]
	check "oldest log deleted (01)" [ ! -e "$DEV_LOADER_PERF_DIR/client-20261201-000001.log" ]
	check "oldest log deleted (04)" [ ! -e "$DEV_LOADER_PERF_DIR/client-20261201-000004.log" ]
	check "newer log kept (05)" [ -e "$DEV_LOADER_PERF_DIR/client-20261201-000005.log" ]
	check "newest old log kept (13)" [ -e "$DEV_LOADER_PERF_DIR/client-20261201-000013.log" ]
	check "unrelated file untouched" [ -f "$DEV_LOADER_PERF_DIR/notes.txt" ]
}

# Real Gradle, not the fake: allJvmArgs leaves out the run task's own jvmArgs,
# so the exec'd client lost --add-exports and died (IllegalAccessError on
# OSXFullScreenAdapter). The print task must report them, pairs intact.
test_print_run_init_reports_the_run_tasks_own_jvm_args() {
	# The plugins' wrappers pin Gradle 8.10, where the bug shows; Gradle 9 does
	# include jvmArgs in allJvmArgs, so a newer gradle on PATH would hide it.
	local gradle_bin="${DEV_LOADER_TEST_GRADLE:-}" g
	if [ -z "$gradle_bin" ]; then
		for g in "$REAL_HOME"/.gradle/wrapper/dists/gradle-8.10-*/*/gradle-8.10/bin/gradle; do
			[ -x "$g" ] && gradle_bin=$g && break
		done
	fi
	if [ -z "$gradle_bin" ]; then
		printf '    (skipped: no Gradle 8.10 wrapper distribution; set DEV_LOADER_TEST_GRADLE)\n'
		return 0
	fi
	local p="$T/print-run-proj" out
	mkdir -p "$p"
	: > "$p/settings.gradle"
	cat > "$p/build.gradle" <<'GRADLE'
apply plugin: 'java'
tasks.register('run', JavaExec) {
	classpath = files()
	mainClass = 'net.example.Main'
	jvmArgs '-ea'
	jvmArgs '--add-exports', 'java.desktop/com.apple.eawt=ALL-UNNAMED'
}
GRADLE
	out=$(cd "$p" && "$gradle_bin" -q --offline devLoaderPrintRun --init-script "$HERE/../scripts/perf/print-run-command-init.gradle" 2>&1)
	check "main class reported" contains "$out" "DEVLOADER_MAIN=net.example.Main"
	check "-ea reported" contains "$out" "DEVLOADER_JVMARG=-ea"
	check "--add-exports flag and value reported in order" contains "$out" "DEVLOADER_JVMARG=--add-exports
DEVLOADER_JVMARG=java.desktop/com.apple.eawt=ALL-UNNAMED"
	check "-ea reported once" [ "$(printf '%s\n' "$out" | grep -cx 'DEVLOADER_JVMARG=-ea')" = 1 ]
}

# ---------------------------------------------------------------------- run

# ONLY=test_name runs one test; TRACE=1 runs the loader under bash -x.
TESTS=${ONLY:-$(declare -F | awk '{print $3}' | grep '^test_')}
for t in $TESTS; do run_test "$t"; done
printf '\n%d passed, %d failed checks\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
