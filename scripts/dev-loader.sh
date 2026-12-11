#!/usr/bin/env bash
#
# Launch one RuneLite developer client with any mix of our plugins, each built
# from its newest main, so they can be tested together.
#
#   scripts/dev-loader.sh                  pick with fzf: All plugins, or Choose...
#   scripts/dev-loader.sh --all            every plugin, no picker
#   scripts/dev-loader.sh --plugins a,b    by directory, slug or display name
#   scripts/dev-loader.sh --fast           skip the plugins' tests
#   scripts/dev-loader.sh --dry-run        print every step, change nothing
#   scripts/dev-loader.sh --keep-session   let the dev client use your RuneLite account session
#   scripts/dev-loader.sh --install-only   build and copy the jars as <slug>.jar, no client
#   scripts/dev-loader.sh --restore        undo a session that died mid-way
#   scripts/dev-loader.sh --no-publish-share   skip copying the jars to the Windows share
#   scripts/dev-loader.sh --debug          pass --debug to RuneLite (off by default to avoid log flood)
#   scripts/dev-loader.sh --no-perf        disable Java Flight Recorder perf monitoring
#   scripts/dev-loader.sh --perf-live      log per-plugin CPU share once a minute while running
#   scripts/dev-loader.sh --perf-summary [FILE]  summarize the latest (or given) .perf/*.jfr recording
#   scripts/dev-loader.sh --merge-all      test, rebase and squash-merge every open PR, no AI
#   scripts/dev-loader.sh --no-prompt      never read stdin: skip the [c]/[m]/[Enter]/[q] menu and go on
#   scripts/dev-loader.sh --dock-name NAME start the client JVM with -Xdock:name=NAME
#   scripts/dev-loader.sh --dock-icon FILE start the client JVM with -Xdock:icon=FILE (--exec only)
#   scripts/dev-loader.sh --exec           become the client: resolve the host plugin's `run` command
#                                          (java, classpath, main class, JVM args) and `exec java`, so
#                                          this process IS the client JVM (RuneLite Dev.app passes it).
#                                          A detached watcher restores everything when the client exits.
#                                          Falls back to `./gradlew run` with a warning if that fails.
#   scripts/dev-loader.sh --progress       show the loading window (on by itself with --exec; never in a
#                                          plain terminal run): scripts/ProgressWindow.java, fed by
#                                          ~/.runelite/dev-loader/progress, which the loader rewrites per step
#   scripts/dev-loader.sh --print-exec FILE like --exec, but write the command to FILE instead of
#                                          running it, then exit 0: NUL-separated client log, working
#                                          dir, java, then the full argv. RuneLite Dev.app's native
#                                          launcher reads it and starts the JVM in its own process
#                                          (so the window belongs to the app). The watcher and lock
#                                          follow DEV_LOADER_WATCH_PID (default: the parent process).
#
# --merge-all (also [m] at the unmerged-work prompt) works through every
# plugin (or --plugins), oldest PR first. Skipped and listed, never merged:
# drafts, PRs not based on main, PRs named in .merge-hold (repo:pr per line),
# every PR of a repo whose origin is under github.com/runelite/, and PRs whose
# mergeable is still UNKNOWN after one re-read (5s later). A PR that is behind
# or conflicting gets the REST update-branch call (merge of main into the PR
# branch, pinned with expected_head_sha); each PR head is tested with
# ./gradlew test, then squash-merged over REST, pinned with `sha` to the tested
# head (GitHub answers 409 when the head moved: reported, never retried).
# Writes use `gh api -X PUT`, not `gh pr merge`: GitHub refuses the GraphQL
# mutations for this account. Failing tests never merge. Nothing is
# force-pushed: a PR that still conflicts becomes one StayPoint fix task.
# Steps go to ~/.runelite/dev-loader/merge-all-<time>.jsonl, then a summary.
# --dry-run prints what each PR would get (and the held list) and makes no
# write call.
#
# What it does, in order:
#   1. Refuses while any RuneLite client is open: both would write the same
#      profile files. (--install-only does not touch profiles, so it runs anyway.)
#   2. Per plugin: git fetch. A clean detached .worktrees/final-main is moved
#      to origin/main and built there. Otherwise: on main and clean,
#      fast-forward to origin/main; dirty, or on another branch, the checkout
#      is left alone and origin/main is built from a temporary worktree.
#   3. Lists open PRs and branches not merged into main, and offers
#      [c] Copy for AI / [Enter] continue / [q] quit. It never builds them.
#   4. Builds. GIM Utilities, when picked, starts the client through its own
#      `./gradlew run` (else the first pick does); every other one is
#      sideloaded as ~/.runelite/sideloaded-plugins/dev-loader--<slug>.jar.
#      Earlier jars there that look like a picked plugin are moved to
#      ~/.runelite/dev-loader/backups/ for the session and put back on exit.
#   5. Takes each picked plugin out of runelite.externalPlugins in every
#      profile, so the Plugin Hub copy does not load next to the dev copy, and
#      puts the exact previous value back when the client exits.
#   6. Before the client starts (and at the end of --install-only), runs
#      scripts/publish-runelite-share.sh so the Windows PC's share
#      (/Users/Shared/RuneLite/plugins) gets the same jars. On by default;
#      silently skipped when /Users/Shared/RuneLite does not exist, and a
#      failure there only warns. --publish-share turns it back on after
#      --no-publish-share.
#
# --install-only stops after the build: each picked plugin except GIM (which
# runs itself) is copied to sideloaded-plugins/<slug>.jar and stays there; the
# jar it replaces is kept under ~/.runelite/dev-loader/backups/.
#
# State lives in ~/.runelite/dev-loader/. See README.md, "The dev loader".

set -uo pipefail

PLUGIN_DIR="${DEV_LOADER_PLUGIN_DIR:-$HOME/Documents/dev/runelite_plugins/10-plugins-owned}"
RL_DIR="$HOME/.runelite"
SIDE_DIR="$RL_DIR/sideloaded-plugins"
PROFILES_DIR="$RL_DIR/profiles2"
STATE_DIR="$RL_DIR/dev-loader"
MANIFEST="$STATE_DIR/sideloaded.manifest"
HUB_STATE="$STATE_DIR/hub-state.tsv"
WT_STATE="$STATE_DIR/worktrees.tsv"
JAR_STATE="$STATE_DIR/stashed-jars.tsv"
LOCK="$STATE_DIR/pid"
# The plugin whose `./gradlew run` hosts the others when it is picked.
LAUNCHER_SLUG="${DEV_LOADER_LAUNCHER:-group-ironman}"
# A long-lived worktree some repos keep at origin/main; reused when clean.
PINNED_WT=".worktrees/final-main"
# Relative --sessionfile paths resolve against ~/.runelite (RuneLite.java,
# ConfigFileConverter), which keeps spaces out of the gradle --args string.
SESSION_REL="dev-loader/session"
JAR_PREFIX="dev-loader--"
HUB_KEY="runelite.externalPlugins"
MAIN_BRANCH="main"
GRADLEW="${DEV_LOADER_GRADLEW:-./gradlew}" # the tests swap in a fake
# The folder shared over SMB as \\<mac>\RuneLite for the Windows PC, and the
# script that fills its plugins/ folder. The tests point both elsewhere.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SHARE_ROOT="${DEV_LOADER_SHARE_DIR:-/Users/Shared/RuneLite}"
PUBLISH_SCRIPT="${DEV_LOADER_PUBLISH:-$SCRIPT_DIR/publish-runelite-share.sh}"
PERF_DIR="${DEV_LOADER_PERF_DIR:-$REPO_ROOT/.perf}"
PERF_KEEP="${DEV_LOADER_PERF_KEEP:-10}"
PERF_SUMMARY_SCRIPT="${DEV_LOADER_PERF_SUMMARY:-$SCRIPT_DIR/perf-summary.sh}"
JFR_INIT_SCRIPT="${DEV_LOADER_JFR_INIT:-$SCRIPT_DIR/perf/jfr-init.gradle}"
JFR_LIVE_JAVA="$SCRIPT_DIR/perf/JfrLive.java"
DOCK_INIT_SCRIPT="${DEV_LOADER_DOCK_INIT:-$SCRIPT_DIR/perf/dock-name-init.gradle}"
DOCK_NAME=""
DOCK_ICON=""
EXEC_CLIENT=0
# The loading window (scripts/ProgressWindow.java, a Swing window run by the JDK's
# single-file launcher): on for --exec (RuneLite Dev.app) and --progress, never for a
# plain terminal run. The loader writes the status file at each step; the window only
# reads it. (It replaced an osascript/JXA window that never appeared, 2026-12-11.)
PROGRESS=0
PROGRESS_ON=0
PROGRESS_FILE="${DEV_LOADER_PROGRESS_FILE:-$RL_DIR/dev-loader/progress}"
PROGRESS_SRC="${DEV_LOADER_PROGRESS_SRC:-$SCRIPT_DIR/ProgressWindow.java}"
PROGRESS_LOG="${DEV_LOADER_APP_LOG:-$RL_DIR/dev-loader/app.log}"
PROGRESS_FAIL_CLOSE="${DEV_LOADER_PROGRESS_FAIL_CLOSE:-20}" # seconds the failure window stays up
PROGRESS_PID=""
PROGRESS_STARTED=""
PRINT_EXEC=""
PRINT_RUN_INIT_SCRIPT="${DEV_LOADER_PRINT_RUN_INIT:-$SCRIPT_DIR/perf/print-run-command-init.gradle}"
NO_PROMPT=0
PERF_LIVE_INTERVAL="${DEV_LOADER_PERF_LIVE_INTERVAL:-60}"
ASK="Give me status and what each one does, and plan what to do with them."
TAB=$'\t'

# git status refreshes the index unless told not to; --dry-run must not write.
export GIT_OPTIONAL_LOCKS=0

DRY_RUN=0
FAST=0
MODE=pick
PLUGIN_ARG=""
KEEP_SESSION=0
INSTALL_ONLY=0
PUBLISH_SHARE=1
CLIENT_DEBUG=0
PERF=1
PERF_LIVE=0
PERF_SUMMARY_MODE=0
PERF_SUMMARY_FILE=""
PERF_JAVA=""
SESSION_STAMP=""
CLIENT_LOG=""
PERF_FILE=""
PERF_REPO_DIR=""
PERF_LIVE_PID=""
PERF_FINISHED=0
RESTORE=0
MERGE_ALL=0
CLEANUP_ARMED=0
WT_ROOT=""
BACKUP_DIR=""
REPORT=""
UNMERGED_COUNT=0

# Picked plugins, as parallel arrays (bash 3.2 has no associative arrays).
P_DIR=()
P_SLUG=()
P_NAME=()
P_SRC=()

say() { printf '%s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die() { progress_fail "$*"; printf 'dev-loader: %s\n' "$*" >&2; exit 1; }
is_dry() { [ "$DRY_RUN" = 1 ]; }

# act <what> <command...>: run it, or under --dry-run only say what would run.
act() {
	local what=$1
	shift
	if is_dry; then
		printf '  [dry-run] %s: %s\n' "$what" "$*"
		return 0
	fi
	"$@"
}

usage() {
	sed -n '3,21s/^# \{0,1\}//p' "$0"
}

parse_args() {
	while [ $# -gt 0 ]; do
		case "$1" in
		--all) MODE=all ;;
		--plugins)
			[ $# -ge 2 ] || die "--plugins needs a comma-separated list"
			MODE=list PLUGIN_ARG=$2
			shift
			;;
		--plugins=*) MODE=list PLUGIN_ARG=${1#*=} ;;
		--fast) FAST=1 ;;
		--dry-run) DRY_RUN=1 ;;
		--keep-session) KEEP_SESSION=1 ;;
		--install-only) INSTALL_ONLY=1 ;;
		--publish-share) PUBLISH_SHARE=1 ;;
		--no-publish-share) PUBLISH_SHARE=0 ;;
		--debug) CLIENT_DEBUG=1 ;;
		--perf) PERF=1 ;;
		--no-perf) PERF=0 PERF_LIVE=0 ;;
		--perf-live) PERF=1 PERF_LIVE=1 ;;
		--perf-summary)
			PERF_SUMMARY_MODE=1
			if [ $# -ge 2 ]; then
				case "$2" in -*) ;; *) PERF_SUMMARY_FILE=$2; shift ;; esac
			fi
			;;
		--perf-summary=*) PERF_SUMMARY_MODE=1 PERF_SUMMARY_FILE=${1#*=} ;;
		--restore) RESTORE=1 ;;
		--merge-all) MERGE_ALL=1 ;;
		--no-prompt) NO_PROMPT=1 ;;
		--dock-name)
			[ $# -ge 2 ] || die "--dock-name needs a name"
			DOCK_NAME=$2
			shift
			;;
		--dock-name=*) DOCK_NAME=${1#*=} ;;
		--dock-icon)
			[ $# -ge 2 ] || die "--dock-icon needs a file"
			DOCK_ICON=$2
			shift
			;;
		--dock-icon=*) DOCK_ICON=${1#*=} ;;
		--exec) EXEC_CLIENT=1 ;;
		--progress) PROGRESS=1 ;;
		--print-exec)
			[ $# -ge 2 ] || die "--print-exec needs a file"
			EXEC_CLIENT=1 PRINT_EXEC=$2
			shift
			;;
		--print-exec=*) EXEC_CLIENT=1 PRINT_EXEC=${1#*=} ;;
		-h | --help) usage; exit 0 ;;
		*) die "unknown option: $1 (try --help)" ;;
		esac
		shift
	done
}

# ----------------------------------------------------------- CSV and props
# runelite.externalPlugins is a plain comma list (Text.toCSV, no spaces).

csv_tokens() { printf '%s\n' "$1" | tr ',' '\n' | grep -v '^$'; }

csv_without() { # csv_without <list> <drops>: the tokens of list that are not in drops
	local out="" t
	while IFS= read -r t; do
		case ",$2," in *",$t,"*) ;; *) out="${out:+$out,}$t" ;; esac
	done < <(csv_tokens "$1")
	printf '%s' "$out"
}

csv_union() { # $1, then any token of $2 not already in it
	local out=$1 t
	while IFS= read -r t; do
		case ",$out," in *",$t,"*) ;; *) out="${out:+$out,}$t" ;; esac
	done < <(csv_tokens "$2")
	printf '%s' "$out"
}

get_prop() { # get_prop <file> <key>: prints the value; fails when the key is absent
	K=$2 awk 'index($0, ENVIRON["K"] "=") == 1 { print substr($0, length(ENVIRON["K"]) + 2); found = 1; exit }
		END { exit !found }' "$1"
}

set_prop() { # set_prop <file> <key> <value>: rewrite that one line, atomically, keeping the file mode
	local tmp="$1.dev-loader.tmp"
	cp -p "$1" "$tmp" || return 1
	K=$2 V=$3 awk 'index($0, ENVIRON["K"] "=") == 1 { if (!done) print ENVIRON["K"] "=" ENVIRON["V"]; done = 1; next }
		{ print }
		END { if (!done) print ENVIRON["K"] "=" ENVIRON["V"] }' "$1" > "$tmp" && mv "$tmp" "$1"
}

# ------------------------------------------------------------- RuneLite state

runelite_running() {
	pgrep -x RuneLite >/dev/null 2>&1 && return 0
	pgrep -f 'net\.runelite\.(client\.RuneLite|launcher\.Launcher)' >/dev/null 2>&1 && return 0
	# A plugin's own `./gradlew run` main class, e.g. GroupIronmanPluginTest.
	pgrep -f 'PluginTest --developer-mode' >/dev/null 2>&1
}

refuse_if_running() {
	if runelite_running; then
		die "RuneLite is running. Close every RuneLite client first: it rewrites the same profile files this changes."
	fi
}

# shellcheck disable=SC2016 # '$rsprofile' is a literal file name prefix
profile_files() { # every user profile; $rsprofile is RuneLite's internal one
	local f
	for f in "$PROFILES_DIR"/*.properties; do
		[ -f "$f" ] || continue
		case "${f##*/}" in '$rsprofile'*) continue ;; esac
		printf '%s\n' "$f"
	done
}

ensure_backup_dir() {
	if [ -z "$BACKUP_DIR" ]; then
		BACKUP_DIR="$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)"
		mkdir -p "$BACKUP_DIR"
	fi
}

backup_profile() {
	ensure_backup_dir
	cp -p "$1" "$BACKUP_DIR/"
}

hub_off() { # hub_off <slug,slug>: take them out of runelite.externalPlugins everywhere
	local f cur new
	while IFS= read -r f; do
		cur=$(get_prop "$f" "$HUB_KEY") || continue
		new=$(csv_without "$cur" "$1")
		[ "$cur" = "$new" ] && continue
		say "Plugin Hub copy off in profile ${f##*/}: $(csv_without "$cur" "$new")"
		is_dry && { say "  [dry-run] would set $HUB_KEY=$new"; continue; }
		backup_profile "$f"
		# Recorded before the write, so a crash between the two still restores.
		printf '%s\t%s\t%s\n' "$f" "$cur" "$new" >> "$HUB_STATE"
		set_prop "$f" "$HUB_KEY" "$new" || die "could not write ${f##*/}"
	done < <(profile_files)
}

restore_profile() { # restore_profile <file> <original value> <value we wrote>
	local f=$1 orig=$2 wrote=$3 cur
	if [ ! -f "$f" ]; then
		warn "profile ${f##*/} no longer exists; not recreating it (backups: $STATE_DIR/backups)"
		return 0
	fi
	cur=$(get_prop "$f" "$HUB_KEY") || cur=""
	if [ "$cur" = "$wrote" ]; then
		set_prop "$f" "$HUB_KEY" "$orig" && say "restored Plugin Hub list in ${f##*/}"
		return
	fi
	# Someone (the dev client) edited the list meanwhile: keep their edit and
	# put back only what we took out.
	local ours
	ours=$(csv_without "$orig" "$wrote")
	set_prop "$f" "$HUB_KEY" "$(csv_union "$cur" "$ours")"
	warn "${f##*/}: Plugin Hub list changed while the client ran; restored $ours and kept the change"
}

restore_hub() {
	[ -s "$HUB_STATE" ] || return 0
	local f orig wrote
	while IFS="$TAB" read -r f orig wrote; do
		if is_dry; then say "  [dry-run] would restore $HUB_KEY=$orig in ${f##*/}"; continue; fi
		restore_profile "$f" "$orig" "$wrote"
	done < "$HUB_STATE"
	act "clear Hub state" rm -f "$HUB_STATE"
}

remove_loader_jars() { # only what the manifest says the loader placed
	[ -f "$MANIFEST" ] || return 0
	local name
	while IFS= read -r name; do
		case "$name" in '' | */* | . | ..) continue ;; esac
		[ -e "$SIDE_DIR/$name" ] && act "remove earlier sideloaded $name" rm -f "$SIDE_DIR/$name"
	done < "$MANIFEST"
	act "clear sideload manifest" rm -f "$MANIFEST"
}

restore_jars() { # put back the jars stash_jars moved aside for the session
	[ -s "$JAR_STATE" ] || return 0
	local orig saved
	while IFS="$TAB" read -r orig saved; do
		[ -f "$saved" ] || continue
		if [ -e "$orig" ]; then
			warn "${orig##*/} exists again; the earlier copy stays in $saved"
			continue
		fi
		act "put back ${orig##*/}" mv "$saved" "$orig"
	done < "$JAR_STATE"
	act "clear jar state" rm -f "$JAR_STATE"
}

remove_worktrees() {
	[ -s "$WT_STATE" ] || return 0
	local repo wt
	while IFS="$TAB" read -r repo wt; do
		act "remove temporary worktree $wt" git -C "$repo" worktree remove --force "$wt" 2>/dev/null ||
			warn "could not remove worktree $wt; run: git -C '$repo' worktree prune"
		act "prune worktrees" git -C "$repo" worktree prune
	done < "$WT_STATE"
	act "clear worktree state" rm -f "$WT_STATE"
}

restore_all() {
	restore_hub
	remove_loader_jars
	restore_jars
	remove_worktrees
	act "forget the dev session file" rm -f "$STATE_DIR/session"
	[ -n "$WT_ROOT" ] && [ -d "$WT_ROOT" ] && rmdir "$WT_ROOT" 2>/dev/null
	return 0
}

has_leftovers() { [ -s "$HUB_STATE" ] || [ -s "$MANIFEST" ] || [ -s "$WT_STATE" ] || [ -s "$JAR_STATE" ]; }

cmd_restore() {
	refuse_if_running
	if ! has_leftovers; then
		say "nothing to restore"
		act "clear lock" rm -f "$LOCK"
		return 0
	fi
	restore_all
	act "clear lock" rm -f "$LOCK"
	say "restored. Full profile copies from each session stay in $STATE_DIR/backups"
}

take_lock() {
	local pid
	pid=$(cat "$LOCK" 2>/dev/null || true)
	if [ -n "$pid" ] && [ "$pid" != "$$" ] && kill -0 "$pid" 2>/dev/null; then
		die "another dev-loader (pid $pid) is running"
	fi
	mkdir -p "$STATE_DIR"
	printf '%s\n' "$$" > "$LOCK"
}

recover_stale() {
	has_leftovers || return 0
	say "The last dev-loader session did not finish; putting things back first."
	restore_all
}

wait_for_client_exit() { # the client saves its profile on the way out; restore after that
	local n=0
	while runelite_running; do
		n=$((n + 1))
		[ "$n" -gt 30 ] && return 1
		sleep 1
	done
	return 0
}

on_exit() {
	local rc=$?
	trap - EXIT INT TERM
	progress_fail "The loader stopped before the client started (status $rc)."
	stop_perf_live
	if [ "$CLEANUP_ARMED" = 2 ]; then # --install-only: only temporary worktrees to drop
		remove_worktrees
		[ -n "$WT_ROOT" ] && [ -d "$WT_ROOT" ] && rmdir "$WT_ROOT" 2>/dev/null
		rm -f "$LOCK"
	elif [ "$CLEANUP_ARMED" = 1 ]; then
		if wait_for_client_exit; then
			finish_perf
			restore_all
			rm -f "$LOCK"
		else
			cleanup_perf_repo
			warn "RuneLite is still running. Close it, then run: $0 --restore"
		fi
	fi
	exit "$rc"
}

# ------------------------------------------------------------------ plugins

plugin_slug() { # the Hub's internal name is the repo's rootProject.name
	local s
	s=$(sed -n "s/^[[:space:]]*rootProject\.name[[:space:]]*=[[:space:]]*['\"]\([^'\"]*\)['\"].*/\1/p" "$1/settings.gradle" 2>/dev/null | head -n 1)
	[ -n "$s" ] || s=$(basename "$1")
	printf '%s' "$s"
}

display_name() {
	local n
	n=$(sed -n 's/^displayName=//p' "$1/runelite-plugin.properties" 2>/dev/null | head -n 1)
	[ -n "$n" ] || n=$(basename "$1")
	printf '%s' "$n"
}

discover_plugins() { # dir<TAB>slug<TAB>displayName per plugin
	local d
	for d in "$PLUGIN_DIR"/*; do
		[ -f "$d/build.gradle" ] || continue
		printf '%s\t%s\t%s\n' "$d" "$(plugin_slug "$d")" "$(display_name "$d")"
	done
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

match_plugins() { # match_plugins <a,b> < discovery lines
	local all want line out=""
	all=$(cat)
	while IFS= read -r want; do
		want=$(lower "$(printf '%s' "$want" | sed 's/^ *//; s/ *$//')")
		[ -n "$want" ] || continue
		line=$(printf '%s\n' "$all" | awk -F'\t' -v w="$want" '{ n = $1; while ((p = index(n, "/")) > 0) n = substr(n, p + 1) }
			tolower(n) == w || tolower($2) == w || tolower($3) == w { print; exit }')
		[ -n "$line" ] || die "no plugin matches \"$want\" in $PLUGIN_DIR"
		printf '%s' "$out" | grep -qxF "$line" || out="$out$line"$'\n'
	done < <(csv_tokens "$1")
	printf '%s' "$out"
}

pick_with_fzf() { # stdin: discovery lines; stdout: the picked ones
	local all choice
	all=$(cat)
	command -v fzf >/dev/null 2>&1 || die "fzf is not installed; use --all or --plugins a,b"
	choice=$(printf 'All plugins\nChoose...\n' | fzf --prompt='Load which plugins? ' --height=40% --reverse) || return 1
	case "$choice" in
	'All plugins') printf '%s\n' "$all" ;;
	'Choose...')
		printf '%s\n' "$all" | fzf --multi --bind 'space:toggle' --delimiter="$TAB" --with-nth=3 \
			--prompt='filter> ' --header='SPACE marks, Enter loads the marked plugins' --height=60% --reverse
		;;
	*) return 1 ;;
	esac
}

select_plugins() {
	local all picked
	all=$(discover_plugins)
	[ -n "$all" ] || die "no plugins (a directory with build.gradle) under $PLUGIN_DIR"
	case "$MODE" in
	all) picked=$all ;;
	list) picked=$(printf '%s\n' "$all" | match_plugins "$PLUGIN_ARG") || exit 1 ;;
	*) picked=$(printf '%s\n' "$all" | pick_with_fzf) || { say "nothing picked"; exit 0; } ;;
	esac
	load_picks < <(printf '%s\n' "$picked")
	[ "${#P_DIR[@]}" -gt 0 ] || { say "nothing picked"; exit 0; }
	launcher_first
}

launcher_first() { # the launcher plugin, when picked, becomes index 0 and runs the client
	local i=0 d s n
	while [ "$i" -lt "${#P_SLUG[@]}" ]; do
		if [ "${P_SLUG[$i]}" = "$LAUNCHER_SLUG" ] && [ "$i" -gt 0 ]; then
			d=${P_DIR[0]} s=${P_SLUG[0]} n=${P_NAME[0]}
			P_DIR[0]=${P_DIR[$i]} P_SLUG[0]=${P_SLUG[$i]} P_NAME[0]=${P_NAME[$i]}
			P_DIR[i]=$d P_SLUG[i]=$s P_NAME[i]=$n
			P_SRC[0]=${P_DIR[0]} P_SRC[i]=${P_DIR[$i]}
			return 0
		fi
		i=$((i + 1))
	done
}

is_sideloaded() { # is_sideloaded <index>: does this plugin go in sideloaded-plugins?
	if [ "$INSTALL_ONLY" = 1 ]; then
		[ "${P_SLUG[$1]}" != "$LAUNCHER_SLUG" ]
	else
		[ "$1" -gt 0 ]
	fi
}

load_picks() {
	local d s n
	while IFS="$TAB" read -r d s n; do
		[ -n "$d" ] || continue
		P_DIR+=("$d")
		P_SLUG+=("$s")
		P_NAME+=("$n")
		P_SRC+=("$d")
	done
}

main_ref() { # origin/main when the remote has it, else local main
	if git -C "$1" rev-parse --verify -q "origin/$MAIN_BRANCH" >/dev/null; then
		printf 'origin/%s' "$MAIN_BRANCH"
	else
		printf '%s' "$MAIN_BRANCH"
	fi
}

make_worktree() { # make_worktree <index>: origin/main in a temporary worktree
	local i=$1 repo=${P_DIR[$1]} ref wt
	ref=$(main_ref "$repo")
	if is_dry; then
		wt="\$TMPDIR/dev-loader.XXXX/${P_SLUG[$i]}"
	else
		[ -n "$WT_ROOT" ] || WT_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/dev-loader.XXXXXX") || die "mktemp failed"
		wt="$WT_ROOT/${P_SLUG[$i]}"
		printf '%s\t%s\n' "$repo" "$wt" >> "$WT_STATE"
	fi
	act "temporary worktree of $ref" git -C "$repo" worktree add --detach --quiet "$wt" "$ref" ||
		die "${P_NAME[$i]}: could not create a worktree of $ref"
	P_SRC[i]=$wt
}

use_pinned_worktree() { # use_pinned_worktree <index>: a clean, detached final-main is moved to main and built there
	local i=$1 repo=${P_DIR[$1]} wt ref
	wt="$repo/$PINNED_WT"
	[ -e "$wt/.git" ] || return 1
	ref=$(main_ref "$repo")
	if git -C "$wt" symbolic-ref -q HEAD >/dev/null; then
		say "${P_NAME[$i]}: $PINNED_WT is on a branch; not moving it"
		return 1
	fi
	if [ -n "$(git -C "$wt" status --porcelain --untracked-files=no)" ]; then
		say "${P_NAME[$i]}: $PINNED_WT has uncommitted changes; not moving it"
		return 1
	fi
	say "${P_NAME[$i]}: moving $PINNED_WT to $ref and building there"
	act "move $PINNED_WT of ${P_NAME[$i]}" git -C "$wt" checkout --quiet --detach "$ref" || return 1
	P_SRC[i]=$wt
}

sync_plugin() { # sync_plugin <index>
	local i=$1 repo=${P_DIR[$1]} name=${P_NAME[$1]} branch dirty
	act "fetch $name" git -C "$repo" fetch --prune --quiet origin || warn "$name: fetch failed; using the refs already here"
	use_pinned_worktree "$i" && return 0
	branch=$(git -C "$repo" symbolic-ref --short -q HEAD || printf '(detached HEAD)')
	dirty=$(git -C "$repo" status --porcelain --untracked-files=no)
	if [ "$branch" = "$MAIN_BRANCH" ] && [ -z "$dirty" ]; then
		say "$name: on main and clean; fast-forwarding to $(main_ref "$repo")"
		act "fast-forward $name" git -C "$repo" merge --ff-only --quiet "$(main_ref "$repo")" && return 0
		warn "$name: main cannot fast-forward (local commits?); building $(main_ref "$repo") separately"
	else
		say "$name: on $branch${dirty:+ with uncommitted changes}; leaving the checkout alone, building $(main_ref "$repo") in a temporary worktree"
	fi
	make_worktree "$i"
}

# ---------------------------------------------------------- unmerged report

PR_JQ='.[] | [.number, .title, .headRefName, .headRefOid, .mergeable,
	([.statusCheckRollup[]? | (if (.conclusion // "") != "" then .conclusion else (.state // .status // "PENDING") end) | ascii_downcase]
		| if length == 0 then "none" else (group_by(.) | map("\(.[0]) \(length)") | join(", ")) end),
	.createdAt, .updatedAt, .url] | @tsv'

open_prs() {
	(cd "$1" && gh pr list --state open --limit 50 \
		--json number,title,headRefName,headRefOid,mergeable,statusCheckRollup,createdAt,updatedAt,url \
		--jq "$PR_JQ") 2>/dev/null
}

merged_pr_heads() { # squash merges leave the branch "unmerged" to git; the PR knows better
	(cd "$1" && gh pr list --state merged --limit 200 --json headRefOid --jq '.[].headRefOid') 2>/dev/null
}

unmerged_branches() { # name<TAB>ref<TAB>where, one per branch, local and origin folded together
	local repo=$1 base
	base=$(main_ref "$repo")
	git -C "$repo" for-each-ref --no-merged="$base" --format='%(refname)' refs/heads refs/remotes/origin |
		awk -v main="$MAIN_BRANCH" '
			$0 == "refs/remotes/origin/HEAD" { next }
			{ ref = $0; n = $0; w = "local"
			  if (sub(/^refs\/remotes\/origin\//, "", n)) w = "origin"; else sub(/^refs\/heads\//, "", n)
			  if (n == main) next
			  if (!(n in where)) { order[++k] = n; where[n] = w; use[n] = ref }
			  else { where[n] = where[n] "+" w; if (w == "origin") use[n] = ref } }
			END { for (i = 1; i <= k; i++) print order[i] "\t" use[order[i]] "\t" where[order[i]] }'
}

ahead_behind() { # "N ahead, M behind" relative to main
	local counts
	counts=$(git -C "$1" rev-list --left-right --count "$(main_ref "$1")...$2" 2>/dev/null) || { printf 'unknown'; return; }
	printf '%s ahead, %s behind' "${counts#*"$TAB"}" "${counts%%"$TAB"*}"
}

last_commit() { git -C "$1" log -1 --format='%s (%cI)' "$2" 2>/dev/null || printf 'unknown'; }

staypoint_ref() { # staypoint/task-<id> branches name their task
	local id line=""
	case "$1" in staypoint/task-*) ;; *) printf 'none'; return ;; esac
	id=${1#staypoint/}
	id=${id%%/*}
	if command -v staypoint >/dev/null 2>&1; then
		line=$(staypoint task show "$id" 2>/dev/null | awk 'NF { print; exit }' | cut -c1-160)
	fi
	printf '%s%s' "$id" "${line:+ ($line)}"
}


# The backticks in these printf formats are Markdown, not command substitution.
# shellcheck disable=SC2016
pr_block() { # pr_block <repo> <one PR TSV line>
	local repo=$1 num title head sha mergeable checks created updated url
	IFS="$TAB" read -r num title head sha mergeable checks created updated url < <(printf '%s\n' "$2")
	printf '### PR #%s: %s\n' "$num" "$title"
	printf -- '- Branch: `%s`\n- Head: `%s`\n- Versus main: %s\n' "$head" "$sha" "$(ahead_behind "$repo" "$sha")"
	printf -- '- Mergeable: %s\n- Checks: %s\n- Created: %s\n- Updated: %s\n' "$mergeable" "$checks" "$created" "$updated"
	printf -- '- StayPoint task: %s\n- Last commit: %s\n- URL: %s\n\n' "$(staypoint_ref "$head")" "$(last_commit "$repo" "$sha")" "$url"
}

# shellcheck disable=SC2016
branch_block() { # branch_block <repo> <name> <ref> <where>
	local sha
	sha=$(git -C "$1" rev-parse "$3")
	printf '### Branch `%s` (no open PR)\n' "$2"
	printf -- '- Where: %s\n- Head: `%s`\n- Versus main: %s\n' "$4" "$sha" "$(ahead_behind "$1" "$3")"
	printf -- '- StayPoint task: %s\n- Last commit (subject, date): %s\n\n' "$(staypoint_ref "$2")" "$(last_commit "$1" "$3")"
}

# shellcheck disable=SC2016
plugin_report() { # plugin_report <index>: Markdown for one plugin, empty when nothing is unmerged
	local i=$1 repo=${P_DIR[$1]} prs merged line name ref where sha body="" n=0
	prs=$(open_prs "$repo") || prs=""
	merged=$(merged_pr_heads "$repo") || merged=""
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		body="$body$(pr_block "$repo" "$line")"$'\n\n'
		n=$((n + 1))
	done < <(printf '%s\n' "$prs")
	while IFS="$TAB" read -r name ref where; do
		[ -n "$name" ] || continue
		printf '%s\n' "$prs" | cut -f3 | grep -qxF "$name" && continue
		sha=$(git -C "$repo" rev-parse "$ref")
		printf '%s\n' "$merged" | grep -qxF "$sha" && continue
		body="$body$(branch_block "$repo" "$name" "$ref" "$where")"$'\n\n'
		n=$((n + 1))
	done < <(unmerged_branches "$repo")
	[ "$n" -gt 0 ] || return 0
	# stderr: this runs inside $(...), and the terminal should see it anyway.
	say "  ${P_NAME[$i]}: $n unmerged (open PRs and branches)" >&2
	printf '## %s (`%s`, %s)\n\n%s' "${P_NAME[$i]}" "${P_SLUG[$i]}" "$repo" "$body"
}

build_report() {
	local i=0 part
	REPORT="# Unmerged work in our RuneLite plugins ($(date +%Y-%m-%d))"$'\n\n'
	REPORT="${REPORT}The dev loader built main for each plugin below and skipped this work."$'\n\n'
	command -v gh >/dev/null 2>&1 || REPORT="${REPORT}(gh is not installed: no PR data, branches only.)"$'\n\n'
	while [ "$i" -lt "${#P_DIR[@]}" ]; do
		part=$(plugin_report "$i")
		if [ -n "$part" ]; then
			REPORT="$REPORT$part"$'\n\n'
			UNMERGED_COUNT=$((UNMERGED_COUNT + 1))
		fi
		i=$((i + 1))
	done
	REPORT="$REPORT"$'\n'"$ASK"
}

warn_unmerged() {
	say "Checking for unmerged PRs and branches..."
	build_report
	[ "$UNMERGED_COUNT" -gt 0 ] || { say "  none"; return 0; }
	say "Unmerged work above is NOT loaded: the dev client gets main only."
	if is_dry; then
		say "  [dry-run] would offer: [c] Copy for AI / [Enter] continue / [q] quit. The text:"
		printf '%s\n' "$REPORT"
		return 0
	fi
	if [ "$NO_PROMPT" = 1 ]; then # RuneLite Dev.app has no terminal: never read stdin
		printf '%s\n' "$REPORT"
		say "--no-prompt: continuing without the unmerged-work menu."
		return 0
	fi
	prompt_unmerged
}

prompt_unmerged() {
	local ans
	while :; do
		printf '[c] Copy for AI  [m] Merge all  [Enter] continue  [q] quit > '
		IFS= read -r ans || ans=""
		case "$ans" in
		m | M)
			merge_all
			say "Main moved. Run the dev loader again to build it."
			exit 0
			;;
		c | C) printf '%s\n' "$REPORT" | pbcopy && say "Copied. Paste it to Claude." ;;
		q | Q) say "Quit before building anything."; exit 0 ;;
		*) return 0 ;;
		esac
	done
}

# ---------------------------------------------------------------- merge all
# [m] Merge all / --merge-all: test and merge every open PR, no AI. Never
# force-pushes; a PR that still conflicts after the REST update-branch call
# becomes one StayPoint fix task. Merges are pinned to the head that was tested.
#
# Every write goes through the REST API (`gh api -X PUT repos/O/R/pulls/N/...`):
# GitHub refuses the GraphQL mutations behind `gh pr merge` and
# `gh pr update-branch` for this account. Both calls carry the head sha
# (`sha` on merge, `expected_head_sha` on update-branch), so a head that moved
# is a 409/422 from GitHub, reported and never retried.
#
# Never touched: draft PRs, PRs not based on main, PRs listed in .merge-hold,
# and any repo whose origin is under github.com/runelite/.

MERGE_ORG="${DEV_LOADER_TASK_ORG:-RuneLite}"
# One `repo:pr` per line (repo is the checkout's directory name; `repo:*` holds
# every PR of that repo); `#` starts a comment. Held PRs are listed, not merged.
MERGE_HOLD="${DEV_LOADER_MERGE_HOLD:-$REPO_ROOT/.merge-hold}"
UNKNOWN_WAIT="${DEV_LOADER_UNKNOWN_WAIT:-5}"  # seconds before the one re-read of mergeable=UNKNOWN
REBASE_WAIT="${DEV_LOADER_REBASE_WAIT:-30}"   # seconds to wait for GitHub's async update-branch to move the head
MERGE_SLUG=""                                 # owner/repo of the repo being worked, for the REST paths
MERGE_PR_FIELDS='.[] | [.number, .isDraft, .mergeable, .mergeStateStatus, .headRefOid, .baseRefName, .createdAt, .headRefName, .title] | @tsv'
MERGE_ROWS=""
MERGE_LOG=""

merge_event() { # merge_event <outcome> <repo dir> <pr> <detail>: one JSONL line and one summary row
	local outcome=$1 repo=$2 pr=$3 detail=$4
	say "  #$pr ${repo##*/}: $outcome: $detail"
	MERGE_ROWS="$MERGE_ROWS$outcome$TAB${repo##*/}$TAB#$pr$TAB$detail"$'\n'
	[ -n "$MERGE_LOG" ] || return 0
	jq -nc --arg ts "$(date -u +%FT%TZ)" --arg outcome "$outcome" --arg repo "$repo" --arg pr "$pr" --arg detail "$detail" \
		'{ts: $ts, outcome: $outcome, repo: $repo, pr: $pr, detail: $detail}' >> "$MERGE_LOG"
}

merge_prs() { (cd "$1" && gh pr list --state open --limit 100 \
	--json number,isDraft,mergeable,mergeStateStatus,headRefOid,baseRefName,createdAt,headRefName,title \
	--jq "sort_by(.createdAt, .number) | $MERGE_PR_FIELDS"); }

pr_head() { (cd "$1" && gh pr view "$2" --json headRefOid --jq .headRefOid); }

pr_state() { # pr_state <repo> <pr>: mergeable<TAB>mergeStateStatus<TAB>head, read fresh
	(cd "$1" && gh pr view "$2" --json mergeable,mergeStateStatus,headRefOid --jq '[.mergeable, .mergeStateStatus, .headRefOid] | @tsv')
}

repo_slug() { (cd "$1" && gh repo view --json nameWithOwner --jq .nameWithOwner); }

gh_put() { # gh_put <repo> <endpoint> [-f k=v]...: a REST PUT; failure text on stdout, one line, trimmed
	local repo=$1 out rc
	shift
	out=$(cd "$repo" && gh api -X PUT "$@" 2>&1)
	rc=$?
	out=$(printf '%s' "$out" | tr '\n\t' '  ')
	printf '%s' "${out:0:200}"
	return $rc
}

is_held() { # is_held <repo dir> <pr>: is repo:pr (or repo:*) in the hold file
	local name=${1##*/} line
	[ -f "$MERGE_HOLD" ] || return 1
	while IFS= read -r line || [ -n "$line" ]; do
		line=$(printf '%s' "${line%%#*}" | tr -d '[:space:]')
		case "$line" in "$name:$2" | "$name:*") return 0 ;; esac
	done < "$MERGE_HOLD"
	return 1
}

list_holds() { # the hold file's live entries, for --dry-run
	local line
	[ -f "$MERGE_HOLD" ] || return 0
	while IFS= read -r line || [ -n "$line" ]; do
		line=$(printf '%s' "${line%%#*}" | tr -d '[:space:]')
		[ -z "$line" ] || say "  held: $line"
	done < "$MERGE_HOLD"
}

is_runelite_origin() { # is_runelite_origin <repo dir>: origin is under github.com/runelite/ (https or ssh)
	local url
	url=$(git -C "$1" config --get remote.origin.url 2>/dev/null | tr '[:upper:]' '[:lower:]')
	case "$url" in *github.com[:/]runelite/*) return 0 ;; esac
	return 1
}

conflict_files() { # conflict_files <repo> <pr> <sha>: files that would conflict with origin/main, space separated; empty when none
	local out
	git -C "$1" fetch --quiet origin "pull/$2/head" 2>/dev/null # the head may not be a local object yet
	set -- "$1" "$3"
	out=$(git -C "$1" merge-tree --write-tree --name-only --no-messages "$(main_ref "$1")" "$2" 2>/dev/null | sed '1d; /^$/,$d')
	printf '%s' "$out" | tr '\n' ' '
}

conflict_task() { # conflict_task <repo> <pr> <title> <files>: exactly one fix task for a PR that will not update
	local repo=$1 pr=$2 title=$3 files=$4 brief
	brief="# Fix conflicts on PR #$pr: $title

The dev loader's Merge all could not bring PR #$pr up to date with $MAIN_BRANCH. It was not force-pushed.
Conflicting files: $files

## Do
Rebase the PR branch onto $MAIN_BRANCH, resolve the conflicts, run ./gradlew test, and push the branch. Do not merge.

## Spec interview
Automated by scripts/dev-loader.sh --merge-all (Board 2026-12-01): conflicts are auto-rebased; only what still conflicts becomes a task. No AI in the loop."
	if staypoint task create --org "$MERGE_ORG" --repo "$repo" -b --kind coding --brief "$brief" "Fix merge conflicts on PR #$pr: $title" >/dev/null 2>&1; then
		merge_event task-created "$repo" "$pr" "conflicts: $files"
	else
		merge_event skipped "$repo" "$pr" "conflicts: $files; the staypoint task could not be created"
	fi
}

test_pr_head() { # test_pr_head <repo> <pr> <sha>: ./gradlew test on exactly that commit; 0 only when green
	local repo=$1 pr=$2 sha=$3 wt rc
	git -C "$repo" fetch --quiet origin "pull/$pr/head" 2>/dev/null || return 2
	[ "$(git -C "$repo" rev-parse FETCH_HEAD)" = "$sha" ] || return 3
	wt=$(mktemp -d "${TMPDIR:-/tmp}/dev-loader-merge.XXXXXX") || return 2
	git -C "$repo" worktree add --detach --quiet "$wt/src" "$sha" || { rm -rf "$wt"; return 2; }
	run_gradle "$wt/src" test >/dev/null 2>&1
	rc=$?
	git -C "$repo" worktree remove --force "$wt/src" 2>/dev/null
	git -C "$repo" worktree prune
	rm -rf "$wt"
	return $rc
}

needs_update() { # needs_update <mergeable> <mergeStateStatus>: behind or conflicting
	case "$1/$2" in CONFLICTING/* | */BEHIND | */DIRTY) return 0 ;; esac
	return 1
}

skip_reason() { # skip_reason <repo> <pr> <draft> <base>: why this PR is never touched; empty when it may go on
	if is_held "$1" "$2"; then printf 'held in .merge-hold'
	elif [ "$3" = true ]; then printf 'draft'
	elif [ "$4" != "$MAIN_BRANCH" ]; then printf 'base is %s, not %s' "$4" "$MAIN_BRANCH"
	fi
}

merge_plan() { # merge_plan <repo> <pr> <mergeable> <state> <sha>: --dry-run's line, no write and no gh call
	local who="  [dry-run] #$2 ${1##*/}:"
	[ "$3" != UNKNOWN ] || say "$who mergeable is UNKNOWN: re-read once after ${UNKNOWN_WAIT}s, skipped if it is still UNKNOWN"
	if needs_update "$3" "$4"; then
		say "$who update the branch (REST update-branch, expected_head_sha=$5); if it conflicts, one fix task; else test, then squash-merge pinned to the new head"
	else
		say "$who test $5, then squash-merge pinned to it"
	fi
}

# The helpers below hand results back through M_MERGEABLE, M_STATE and M_SHA,
# which merge_one declares local (bash scoping is dynamic).

settle_unknown() { # settle_unknown <repo> <pr>: one re-read of a mergeable that GitHub had not computed yet
	local row
	sleep "$UNKNOWN_WAIT"
	row=$(pr_state "$1" "$2") || return 1
	IFS="$TAB" read -r M_MERGEABLE M_STATE M_SHA <<< "$row"
	[ -n "$M_SHA" ] && [ "$M_MERGEABLE" != UNKNOWN ] && [ -n "$M_MERGEABLE" ]
}

update_branch() { # update_branch <repo> <pr> <title>: REST update-branch pinned to M_SHA; 0 when M_SHA is the new head
	local repo=$1 pr=$2 title=$3 old=$M_SHA out files waited=0
	if ! out=$(gh_put "$repo" "repos/$MERGE_SLUG/pulls/$pr/update-branch" -f "expected_head_sha=$old"); then
		files=$(conflict_files "$repo" "$pr" "$old")
		if [ -n "${files// /}" ]; then
			conflict_task "$repo" "$pr" "$title" "$files"
		else
			merge_event skipped "$repo" "$pr" "update-branch refused with no conflicting file: $out"
		fi
		return 1
	fi
	# GitHub updates the branch asynchronously; wait for the head to move, then pin to whatever it is.
	M_SHA=$(pr_head "$repo" "$pr") || M_SHA=""
	while [ "$M_SHA" = "$old" ] && [ "$waited" -lt "$REBASE_WAIT" ]; do
		sleep 2
		waited=$((waited + 2))
		M_SHA=$(pr_head "$repo" "$pr") || M_SHA=""
	done
	[ -n "$M_SHA" ] || { merge_event skipped "$repo" "$pr" "could not read the head after the update"; return 1; }
}

merge_put() { # merge_put <repo> <pr> <rebased 0|1>: squash merge over REST, pinned to M_SHA; a 409 is reported, never retried
	local repo=$1 pr=$2 rebased=$3 out
	if out=$(gh_put "$repo" "repos/$MERGE_SLUG/pulls/$pr/merge" -f "sha=$M_SHA" -f merge_method=squash); then
		if [ "$rebased" = 1 ]; then
			merge_event rebased-merged "$repo" "$pr" "updated, tested and squash-merged at $M_SHA"
		else
			merge_event merged "$repo" "$pr" "tested and squash-merged at $M_SHA"
		fi
		return 0
	fi
	case "$out" in
	*409* | *"Head branch was modified"*) merge_event skipped "$repo" "$pr" "head moved before the merge (HTTP 409, not retried): $out" ;;
	*) merge_event skipped "$repo" "$pr" "merge refused at $M_SHA: $out" ;;
	esac
}

merge_one() { # merge_one <repo> <number> <draft> <mergeable> <state> <sha> <base> <title>
	local repo=$1 pr=$2 draft=$3 M_MERGEABLE=$4 M_STATE=$5 M_SHA=$6 base=$7 title=$8 rebase=0 rc cur reason
	reason=$(skip_reason "$repo" "$pr" "$draft" "$base")
	if [ -n "$reason" ]; then merge_event skipped "$repo" "$pr" "$reason"; return 0; fi
	if is_dry; then merge_plan "$repo" "$pr" "$M_MERGEABLE" "$M_STATE" "$M_SHA"; return 0; fi
	if [ "$M_MERGEABLE" = UNKNOWN ] && ! settle_unknown "$repo" "$pr"; then
		merge_event skipped "$repo" "$pr" "mergeable is UNKNOWN after one re-read; not guessing"
		return 0
	fi
	if needs_update "$M_MERGEABLE" "$M_STATE"; then
		rebase=1
		update_branch "$repo" "$pr" "$title" || return 0
	fi
	test_pr_head "$repo" "$pr" "$M_SHA"
	rc=$?
	case "$rc" in
	0) ;;
	1) merge_event failed-tests "$repo" "$pr" "./gradlew test failed on $M_SHA"; return 0 ;;
	3) merge_event skipped "$repo" "$pr" "head moved while fetching; refusing to merge an untested commit"; return 0 ;;
	*) merge_event skipped "$repo" "$pr" "could not fetch or check out the head"; return 0 ;;
	esac
	cur=$(pr_head "$repo" "$pr") || cur=""
	if [ "$cur" != "$M_SHA" ]; then
		merge_event skipped "$repo" "$pr" "head moved after the tests ($M_SHA -> ${cur:-unknown}); refusing to merge"
		return 0
	fi
	merge_put "$repo" "$pr" "$rebase"
}

merge_repo() { # merge_repo <index>: oldest PR first, re-listing and re-fetching after each merge
	local i=$1 repo=${P_DIR[$1]} seen="" num draft mergeable state sha base created branch title prs found
	say "${P_NAME[$i]}:"
	if is_runelite_origin "$repo"; then
		merge_event skipped "$repo" all "origin is under github.com/runelite/: RuneLite's own repos are never merged from here"
		return 0
	fi
	if ! is_dry; then
		MERGE_SLUG=$(repo_slug "$repo") && [ -n "$MERGE_SLUG" ] || { warn "${P_NAME[$i]}: could not read owner/repo from gh"; return 0; }
	fi
	act "fetch ${P_NAME[$i]}" git -C "$repo" fetch --prune --quiet origin || warn "${P_NAME[$i]}: fetch failed"
	while :; do
		prs=$(merge_prs "$repo") || { warn "${P_NAME[$i]}: could not list PRs (gh)"; return 0; }
		found=0
		while IFS="$TAB" read -r num draft mergeable state sha base created branch title; do
			[ -n "$num" ] || continue
			case ",$seen," in *",$num,"*) continue ;; esac
			seen="$seen,$num"
			found=1
			merge_one "$repo" "$num" "$draft" "$mergeable" "$state" "$sha" "$base" "$title"
			is_dry || git -C "$repo" fetch --prune --quiet origin
			break # the list is stale after a merge: ask GitHub again
		done < <(printf '%s\n' "$prs")
		[ "$found" = 1 ] || break
	done
}

merge_summary() {
	local o n
	say ""
	say "Merge all summary"
	printf '%-16s %s\n' OUTCOME COUNT
	for o in merged rebased-merged failed-tests task-created skipped; do
		n=$(printf '%s' "$MERGE_ROWS" | awk -F'\t' -v o="$o" '$1 == o' | wc -l | tr -d ' ')
		printf '%-16s %s\n' "$o" "$n"
	done
	if [ -n "$MERGE_ROWS" ]; then
		say ""
		printf '%s' "$MERGE_ROWS" | awk -F'\t' '{ printf "%-16s %-28s %-6s %s\n", $1, $2, $3, $4 }'
	fi
	[ -z "$MERGE_LOG" ] || say "Log: $MERGE_LOG"
}

merge_all() { # over the picked plugins (P_DIR)
	local i
	command -v gh >/dev/null 2>&1 || die "gh is not installed"
	command -v jq >/dev/null 2>&1 || die "jq is not installed"
	MERGE_ROWS=""
	if is_dry; then
		say "[dry-run] nothing is updated, tested, merged, logged or created; this is what each PR would get:"
		list_holds
	else
		mkdir -p "$STATE_DIR"
		MERGE_LOG="$STATE_DIR/merge-all-$(date +%Y%m%d-%H%M%S).jsonl"
	fi
	for i in "${!P_DIR[@]}"; do merge_repo "$i"; done
	is_dry || merge_summary
}

cmd_merge_all() {
	[ "$MODE" != pick ] || MODE=all
	select_plugins
	merge_all
}

# ------------------------------------------------------- build and sideload

run_gradle() { # run_gradle <dir> <gradle args...>
	local src=$1
	shift
	(cd "$src" && "$GRADLEW" "$@")
}

plugin_jar() { # newest plain jar in build/libs; a shadow jar would carry the whole client
	local f best=""
	for f in "$1"/*.jar; do
		[ -f "$f" ] || continue
		case "$f" in *-all.jar | *-shadow.jar | *-sources.jar | *-javadoc.jar) continue ;; esac
		if [ -z "$best" ] || [ "$f" -nt "$best" ]; then best=$f; fi
	done
	[ -n "$best" ] || return 1
	printf '%s' "$best"
}

build_plugin() { # build_plugin <index>: the launcher runs through `gradlew run`, the rest need a jar
	local i=$1 name=${P_NAME[$1]}
	local -a tasks=()
	if [ "$INSTALL_ONLY" = 1 ] && ! is_sideloaded "$i"; then
		# A client may be running from this very checkout; its next run builds it.
		say "$name: runs the client itself; not built here (cd ${P_SRC[$i]} && ./gradlew run)"
		return 0
	fi
	[ "$FAST" = 1 ] || tasks+=(test)
	is_sideloaded "$i" && tasks+=(jar)
	[ "${#tasks[@]}" -gt 0 ] || return 0
	progress_build "$((i + 1))" "${#P_DIR[@]}"
	say "Building $name (${tasks[*]})"
	act "build $name" run_gradle "${P_SRC[$i]}" "${tasks[@]}" || die "$name: build failed"
}

sideload_plugin() { # sideload_plugin <index>
	local i=$1 name jar
	if [ "$INSTALL_ONLY" = 1 ]; then
		name="${P_SLUG[$i]}.jar"
	else
		name="$JAR_PREFIX${P_SLUG[$i]}.jar"
	fi
	if is_dry; then
		say "  [dry-run] copy ${P_SRC[$i]}/build/libs/<jar> to $SIDE_DIR/$name"
		return 0
	fi
	jar=$(plugin_jar "${P_SRC[$i]}/build/libs") || die "${P_NAME[$i]}: no jar in build/libs"
	mkdir -p "$SIDE_DIR" "$STATE_DIR"
	# In the manifest before the copy, so a crash in between still cleans up.
	# --install-only jars are meant to stay, so they are not listed.
	[ "$INSTALL_ONLY" = 1 ] || printf '%s\n' "$name" >> "$MANIFEST"
	cp "$jar" "$SIDE_DIR/$name" || die "could not copy $jar"
	say "Sideloaded ${P_NAME[$i]} as $name ($(git -C "${P_SRC[$i]}" rev-parse --short HEAD 2>/dev/null))"
}

jar_owner() { # jar_owner <file name>: index of the picked plugin it looks like, if any
	local base i=0
	base=$(lower "$1")
	while [ "$i" -lt "${#P_SLUG[@]}" ]; do
		case "$base" in *"${P_SLUG[$i]}"*) printf '%s' "$i"; return 0 ;; esac
		i=$((i + 1))
	done
	return 1
}

stash_jars() { # earlier jars of a picked plugin would load twice: move them to the backups
	local f base owner keep
	for f in "$SIDE_DIR"/*.jar; do
		[ -f "$f" ] || continue
		base=${f##*/}
		owner=$(jar_owner "$base") || {
			warn "$f is not one of the picked plugins; the dev client loads it too (left alone)"
			continue
		}
		# --install-only only replaces the jars it is about to write.
		[ "$INSTALL_ONLY" = 1 ] && ! is_sideloaded "$owner" && continue
		keep="moved for this session; put back when the client exits"
		[ "$INSTALL_ONLY" = 1 ] && keep="replaced"
		say "Backing up $base (looks like ${P_NAME[$owner]}): $keep"
		if is_dry; then
			say "  [dry-run] would move $f to $STATE_DIR/backups/<time>/sideloaded-plugins/"
			continue
		fi
		ensure_backup_dir
		mkdir -p "$BACKUP_DIR/sideloaded-plugins"
		# Recorded before the move, so a crash between the two still restores.
		[ "$INSTALL_ONLY" = 1 ] || printf '%s\t%s\n' "$f" "$BACKUP_DIR/sideloaded-plugins/$base" >> "$JAR_STATE"
		mv "$f" "$BACKUP_DIR/sideloaded-plugins/$base" || die "could not move $f"
	done
}

# ---------------------------------------------------- JFR performance monitor

find_java_bin() {
	if [ -n "${DEV_LOADER_JAVA:-}" ]; then
		[ -x "$DEV_LOADER_JAVA" ] && { printf '%s' "$DEV_LOADER_JAVA"; return 0; }
		command -v "$DEV_LOADER_JAVA" 2>/dev/null && return 0
		return 1
	fi
	if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then
		printf '%s' "$JAVA_HOME/bin/java"
		return 0
	fi
	command -v java 2>/dev/null
}

find_jfr_bin() {
	local java_bin=$1 java_home
	if [ -n "${DEV_LOADER_JFR:-}" ]; then
		[ -x "$DEV_LOADER_JFR" ] && { printf '%s' "$DEV_LOADER_JFR"; return 0; }
		command -v "$DEV_LOADER_JFR" 2>/dev/null && return 0
		return 1
	fi
	command -v jfr 2>/dev/null && return 0
	if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/jfr" ]; then
		printf '%s' "$JAVA_HOME/bin/jfr"
		return 0
	fi
	# On macOS /usr/bin/java dispatches to the active JDK while /usr/bin/jfr
	# does not exist; ask java itself for java.home.
	java_home=$("$java_bin" -XshowSettings:properties -version 2>&1 |
		sed -n 's/^[[:space:]]*java\.home[[:space:]]*=[[:space:]]*//p' | head -n 1)
	if [ -n "$java_home" ] && [ -x "$java_home/bin/jfr" ]; then
		printf '%s' "$java_home/bin/jfr"
		return 0
	fi
	return 1
}

java_major_version() {
	local ver
	ver=$("$1" -XshowSettings:properties -version 2>&1 |
		sed -n 's/^[[:space:]]*java\.specification\.version[[:space:]]*=[[:space:]]*//p' | head -n 1)
	case "$ver" in
	1.*) printf '%s' "${ver#1.}" ;;
	*[!0-9]* | '') printf '0' ;;
	*) printf '%s' "$ver" ;;
	esac
}

prune_perf_files() { # prune_perf_files <prefix> <suffix> [keep]: keep newest N matching files
	local prefix=$1 suffix=$2 keep=${3:-$PERF_KEEP}
	local f mtime total=0 kept=0 path
	is_dry && return 0
	[ -d "$PERF_DIR" ] || return 0
	for f in "$PERF_DIR/${prefix}"*"${suffix}"; do
		[ -f "$f" ] || continue
		total=$((total + 1))
	done
	[ "$total" -gt "$keep" ] || return 0
	while IFS="$TAB" read -r _ path; do
		kept=$((kept + 1))
		if [ "$kept" -gt "$keep" ]; then
			rm -f "$path"
		fi
	done < <(
		for f in "$PERF_DIR/${prefix}"*"${suffix}"; do
			[ -f "$f" ] || continue
			mtime=$(stat -f '%m' "$f" 2>/dev/null || stat -c '%Y' "$f" 2>/dev/null || printf '0')
			printf '%s\t%s\n' "$mtime" "$f"
		done | LC_ALL=C sort -t "$TAB" -k1,1nr -k2,2r
	)
}

prepare_client_log() {
	[ -n "$SESSION_STAMP" ] || SESSION_STAMP=$(date +%Y%m%d-%H%M%S)
	CLIENT_LOG="$PERF_DIR/client-$SESSION_STAMP.log"
	is_dry && return 0
	mkdir -p "$PERF_DIR" || {
		warn "could not create perf directory $PERF_DIR; client output will stay on this terminal."
		CLIENT_LOG=""
		return 0
	}
	: > "$CLIENT_LOG" || {
		warn "could not open client log $CLIENT_LOG; client output will stay on this terminal."
		CLIENT_LOG=""
		return 0
	}
	prune_perf_files "client-" ".log"
}

prepare_perf() {
	[ "$PERF" = 1 ] || return 0
	PERF_JAVA=$(find_java_bin) || {
		warn "java is not installed; starting without JFR perf monitoring (pass --no-perf to silence)."
		PERF=0 PERF_LIVE=0
		return 0
	}
	if ! find_jfr_bin "$PERF_JAVA" >/dev/null; then
		warn "Java Flight Recorder (jfr) is not available with the installed JDK ($PERF_JAVA); starting without perf monitoring (install JDK 11+ or set JAVA_HOME, or pass --no-perf)."
		PERF=0 PERF_LIVE=0
		return 0
	fi
	if [ ! -f "$JFR_INIT_SCRIPT" ]; then
		warn "JFR init script missing ($JFR_INIT_SCRIPT); starting without perf monitoring."
		PERF=0 PERF_LIVE=0
		return 0
	fi

	[ -n "$SESSION_STAMP" ] || SESSION_STAMP=$(date +%Y%m%d-%H%M%S)
	PERF_FILE="$PERF_DIR/session-$SESSION_STAMP.jfr"
	if ! is_dry; then
		mkdir -p "$PERF_DIR" || {
			warn "could not create perf directory $PERF_DIR; starting without perf monitoring."
			PERF=0 PERF_LIVE=0 PERF_FILE=""
			return 0
		}
		prune_perf_files "session-" ".jfr"
	fi

	if [ "$PERF_LIVE" = 1 ]; then
		local major
		major=$(java_major_version "$PERF_JAVA")
		if [ "$major" -lt 14 ]; then
			warn "--perf-live requires JDK 14+ (found JDK $major); recording will still be summarized on exit."
			PERF_LIVE=0
		elif [ ! -f "$JFR_LIVE_JAVA" ]; then
			warn "live perf watcher missing ($JFR_LIVE_JAVA); recording will still be summarized on exit."
			PERF_LIVE=0
		elif is_dry; then
			PERF_REPO_DIR="\$TMPDIR/dev-loader-jfr.XXXX"
		else
			PERF_REPO_DIR=$(mktemp -d "${TMPDIR:-/tmp}/dev-loader-jfr.XXXXXX") || {
				warn "could not create temp JFR repository; disabling --perf-live."
				PERF_LIVE=0 PERF_REPO_DIR=""
			}
		fi
	fi
}

start_perf_live() {
	[ "$PERF_LIVE" = 1 ] && [ -n "$PERF_REPO_DIR" ] || return 0
	if is_dry; then
		say "  [dry-run] start live perf view (every ${PERF_LIVE_INTERVAL}s): $PERF_JAVA $JFR_LIVE_JAVA $PERF_REPO_DIR --interval $PERF_LIVE_INTERVAL"
		return 0
	fi
	"$PERF_JAVA" "$JFR_LIVE_JAVA" "$PERF_REPO_DIR" --interval "$PERF_LIVE_INTERVAL" &
	PERF_LIVE_PID=$!
}

stop_perf_live() {
	if [ -n "$PERF_LIVE_PID" ]; then
		kill "$PERF_LIVE_PID" 2>/dev/null || true
		wait "$PERF_LIVE_PID" 2>/dev/null || true
		PERF_LIVE_PID=""
	fi
}

cleanup_perf_repo() {
	if [ -n "$PERF_REPO_DIR" ] && [ -d "$PERF_REPO_DIR" ]; then
		rm -rf "$PERF_REPO_DIR" 2>/dev/null || true
	fi
	PERF_REPO_DIR=""
}

finish_perf() {
	[ "$PERF_FINISHED" = 0 ] || return 0
	PERF_FINISHED=1
	stop_perf_live
	cleanup_perf_repo
	[ "$PERF" = 1 ] && [ -n "$PERF_FILE" ] || return 0
	if is_dry; then
		say "  [dry-run] summarize perf recording on exit: $PERF_SUMMARY_SCRIPT $PERF_FILE"
		return 0
	fi
	if [ ! -s "$PERF_FILE" ]; then
		say "Perf: no JFR recording written at $PERF_FILE${CLIENT_LOG:+ (check $CLIENT_LOG)}"
		return 0
	fi
	prune_perf_files "session-" ".jfr"
	if [ ! -x "$PERF_SUMMARY_SCRIPT" ]; then
		warn "perf summary script missing or not executable ($PERF_SUMMARY_SCRIPT); recording kept at $PERF_FILE"
		return 0
	fi
	say ""
	DEV_LOADER_PERF_DIR="$PERF_DIR" "$PERF_SUMMARY_SCRIPT" "$PERF_FILE" ||
		warn "perf summary failed; recording kept at $PERF_FILE"
}

cmd_perf_summary() {
	[ -x "$PERF_SUMMARY_SCRIPT" ] || die "perf summary script not found: $PERF_SUMMARY_SCRIPT"
	if [ -n "$PERF_SUMMARY_FILE" ]; then
		DEV_LOADER_PERF_DIR="$PERF_DIR" "$PERF_SUMMARY_SCRIPT" "$PERF_SUMMARY_FILE"
	else
		DEV_LOADER_PERF_DIR="$PERF_DIR" "$PERF_SUMMARY_SCRIPT"
	fi
}

# notify <text>: a macOS banner, only for --exec (RuneLite Dev.app has no
# terminal, so a slow first build would look like a hang). Never fatal.
notify() {
	{ [ "$EXEC_CLIENT" = 1 ] && ! is_dry; } || return 0
	if [ -n "${DEV_LOADER_NOTIFY:-}" ]; then
		"$DEV_LOADER_NOTIFY" "$1" || true
	else
		osascript -e "display notification \"$1\" with title \"${DOCK_NAME:-RuneLite Dev}\"" >/dev/null 2>&1 || true
	fi
}

# ------------------------------------------------------- loading window
# The status file is the whole interface: key=value lines (state, percent, text,
# log), rewritten whole and moved into place, so the window never reads half a
# write. Values are one line: a plugin name with a newline in it cannot add a
# key. Every function is a no-op unless the window is on, and never fatal.

progress_wanted() { { [ "$EXEC_CLIENT" = 1 ] || [ "$PROGRESS" = 1 ]; } && ! is_dry; }

# progress_set <state> <percent> <text>
progress_set() {
	[ "$PROGRESS_ON" = 1 ] || return 0
	local text=${3//$'\n'/ }
	text=${text//$'\r'/ }
	{
		printf 'state=%s\npercent=%s\ntext=%s\nlog=%s\n' "$1" "$2" "$text" "$PROGRESS_LOG"
	} > "$PROGRESS_FILE.tmp" 2>/dev/null && mv -f "$PROGRESS_FILE.tmp" "$PROGRESS_FILE" 2>/dev/null || true
	return 0
}

# progress_java: the java that runs the window (a JDK 11+: it runs the .java file itself).
# Dev.app starts with a bare PATH, so JAVA_HOME and /usr/libexec/java_home come first.
progress_java() {
	local j
	if [ -n "${DEV_LOADER_PROGRESS_JAVA:-}" ]; then printf '%s' "$DEV_LOADER_PROGRESS_JAVA"; return 0; fi
	if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then printf '%s' "$JAVA_HOME/bin/java"; return 0; fi
	if [ -x /usr/libexec/java_home ] && j=$(/usr/libexec/java_home 2>/dev/null) && [ -x "$j/bin/java" ]; then
		printf '%s' "$j/bin/java"
		return 0
	fi
	command -v java
}

# progress_start: write the first line, then start the window on it.
progress_start() {
	progress_wanted || return 0
	mkdir -p "$STATE_DIR" 2>/dev/null || return 0
	PROGRESS_ON=1
	progress_set building 2 "Updating plugins"
	local java
	java=$(progress_java) || { warn "no java found for the loading window; continuing without it."; return 0; }
	# UIElement: no Dock icon of its own (the client owns the Dock icon). headless=false
	# in case JAVA_TOOL_OPTIONS says otherwise. The last argument is this loader's PID:
	# the window closes itself if the loader dies without a word. Not `nohup`: it
	# cannot run a shell function (the tests' fake java). disown keeps the shell's exit
	# from hanging it up.
	"$java" -Djava.awt.headless=false -Dapple.awt.UIElement=true -XX:TieredStopAtLevel=1 \
		"$PROGRESS_SRC" "$PROGRESS_FILE" "${DOCK_ICON:-}" "${DOCK_NAME:-RuneLite Dev}" "$PROGRESS_LOG" "$PROGRESS_FAIL_CLOSE" "$$" \
		>>"$STATE_DIR/progress-window.log" 2>&1 </dev/null &
	PROGRESS_PID=$!
	PROGRESS_STARTED=$(ps -p "$PROGRESS_PID" -o lstart= 2>/dev/null || true)
	disown "$PROGRESS_PID" 2>/dev/null || true
}

# progress_build <index> <count>: the build steps share 10..85 percent.
progress_build() {
	progress_set building $((10 + 75 * ($1 - 1) / $2)) "Building ${P_NAME[$1 - 1]} ($1 of $2)"
}

# progress_fail <text>: the window shows the text and "Show log", then closes
# itself after PROGRESS_FAIL_CLOSE seconds (Board 2026-12-11). The terminal gets
# the log path. This process is about to exit, so a detached timer also kills the
# window a few seconds after that deadline: a window that cannot close itself
# (stuck, or never read the file) must not be left behind.
progress_fail() {
	[ "$PROGRESS_ON" = 1 ] || return 0
	progress_set failed 100 "$1"
	PROGRESS_ON=0 # the failed line stays until the window closes itself
	printf 'dev-loader: log: %s\n' "$PROGRESS_LOG" >&2
	local pid=${PROGRESS_PID:-} started=${PROGRESS_STARTED:-}
	[ -n "$pid" ] || return 0
	(
		sleep $((PROGRESS_FAIL_CLOSE + 5))
		# same process as started (not a reused pid): same start time
		[ "$(ps -p "$pid" -o lstart= 2>/dev/null || true)" = "$started" ] && kill "$pid" 2>/dev/null
		exit 0
	) >/dev/null 2>&1 </dev/null &
	disown $! 2>/dev/null || true
}

progress_done() { progress_set done 100 "Starting RuneLite"; PROGRESS_ON=0; }

# Detached watcher for --exec. The EXIT trap that normally puts everything back
# dies with the exec, so a separate process waits for the client PID (the same
# PID as this loader) to go away, then runs --restore and the perf summary.
start_exec_watcher() {
	# The log is opened here, by the loader, and the watcher inherits the open file.
	# Opening it in the forked child failed in Dev.app's first real launch
	# ("Operation not permitted" on the append, while this process wrote it fine), and
	# a watcher that never starts leaves the sideload folder and lock behind.
	{ exec 3>>"${CLIENT_LOG:-/dev/null}"; } 2>/dev/null || {
		warn "--exec: cannot append to the client log ${CLIENT_LOG:-}; the watcher's output is dropped."
		exec 3>>/dev/null
	}
	nohup bash -c '
		pid=$1 loader=$2 summary=$3 jfr=$4
		while kill -0 "$pid" 2>/dev/null; do sleep 1; done
		sleep 2
		"$loader" --restore
		if [ -n "$jfr" ] && [ -s "$jfr" ] && [ -x "$summary" ]; then "$summary" "$jfr"; fi
	' _ "${1:-$$}" "$SCRIPT_DIR/dev-loader.sh" "$PERF_SUMMARY_SCRIPT" "${PERF_FILE:-}" \
		>&3 2>&1 </dev/null &
	EXEC_WATCHER_PID=$!
	disown "$EXEC_WATCHER_PID" 2>/dev/null || true
	exec 3>&-
}

# exec_classpath_check <classpath> <main class>: before the loader becomes the client,
# prove the JVM it is about to start can reach its main class, and write what it found
# to the log (Board 2026-12-11: Dev.app's exec'd client died with "Could not find or
# load main class" although the .class file was on disk; the cause was never seen).
# Returns 1, with the reason in EXEC_CHECK_WHY, when the exec would fail that way:
#   - the main class file is in a classpath directory but this process cannot open it
#     (macOS privacy / permissions), or
#   - it is in none of the existing directories and a classpath directory is missing
#     (the build that makes it did not run).
# Jars are not opened: a class that lives in one cannot be told from here.
EXEC_CHECK_WHY=""
exec_classpath_check() {
	local rel="${2//.//}.class" entry found="" n=0 missing=0 first_missing="" err="" status
	local -a entries=()
	IFS=: read -r -a entries <<< "$1"
	for entry in ${entries[@]+"${entries[@]}"}; do
		n=$((n + 1))
		if [ ! -e "$entry" ]; then
			missing=$((missing + 1))
			case "$entry" in *.jar) ;; *) [ -n "$first_missing" ] || first_missing=$entry ;; esac
		elif [ -z "$found" ] && [ -f "$entry/$rel" ]; then
			found="$entry/$rel"
		fi
	done
	if [ -n "$found" ]; then
		err=$({ head -c 4 < "$found" > /dev/null; } 2>&1) && status=readable || status="UNREADABLE (${err:-unknown error})"
	elif [ -n "$first_missing" ]; then
		status="NOT BUILT (classpath directory missing: $first_missing)"
	else
		status="not in a directory entry (jar or unknown)"
	fi
	say "Exec check: $n classpath entries ($missing missing); main class file ${found:-$rel}: $status"
	case "$status" in
	UNREADABLE* | "NOT BUILT"*) EXEC_CHECK_WHY=$status; return 1 ;;
	esac
	return 0
}

# exec_jvm_finish: EXEC_JVM is what Gradle's allJvmArgs listed, EXEC_JVMX what the run
# task's own jvmArgs listed. Board 2026-12-11, twice: Dev.app's exec'd client died with
# "Assertions are not enabled, add -ea to your VM options" because the java line had
# the default -D properties and none of `run`'s own arguments (no -ea, no
# --add-exports, no JFR). Gradle's view of them is not something to trust blindly, so:
#   1. add the explicit jvmArgs allJvmArgs did not list;
#   2. then make sure what RuneLite's developer client cannot start without is there,
#      whatever Gradle said: -ea (unless -da was asked for by name), and on macOS the
#      com.apple.eawt export (RuneLite's OSXFullScreenAdapter dies without it).
#      Every addition is logged, so app.log says where the line came from;
#   3. if perf monitoring is on and JFR still is not in the line, add it.
# Bash 3.2 (no namerefs): works on the EXEC_JVM and EXEC_JVMX globals.
EXEC_JVM=()
EXEC_JVMX=()
exec_jvm_finish() {
	local a x seen have_ea=0 have_da=0 have_exports=0 have_jfr=0 q
	for x in ${EXEC_JVMX[@]+"${EXEC_JVMX[@]}"}; do
		seen=0
		for a in ${EXEC_JVM[@]+"${EXEC_JVM[@]}"}; do [ "$a" = "$x" ] && { seen=1; break; }; done
		[ "$seen" = 1 ] || EXEC_JVM+=("$x")
	done
	for a in ${EXEC_JVM[@]+"${EXEC_JVM[@]}"}; do
		case "$a" in
		-ea | -enableassertions) have_ea=1 ;;
		-da | -disableassertions) have_da=1 ;;
		*com.apple.eawt*) have_exports=1 ;;
		-XX:StartFlightRecording*) have_jfr=1 ;;
		esac
	done
	if [ "$have_ea" = 0 ] && [ "$have_da" = 0 ]; then
		EXEC_JVM+=("-ea")
		say "Exec: added -ea (Gradle did not list it; the client refuses to start without it)."
	fi
	if [ "$have_exports" = 0 ] && [ "${DEV_LOADER_UNAME:-$(uname -s)}" = Darwin ]; then
		EXEC_JVM+=("--add-exports=java.desktop/com.apple.eawt=ALL-UNNAMED")
		say "Exec: added --add-exports=java.desktop/com.apple.eawt=ALL-UNNAMED (Gradle did not list it; the macOS client needs it)."
	fi
	if [ "$have_jfr" = 0 ] && [ "$PERF" = 1 ] && [ -n "${PERF_FILE:-}" ]; then
		q=$PERF_FILE
		case "$q" in *" "* | *,*) q="\"$q\"" ;; esac
		EXEC_JVM+=("-XX:FlightRecorderOptions=stackdepth=128" "-XX:StartFlightRecording=dumponexit=true,filename=$q,settings=profile,disk=true,maxsize=256m")
		say "Exec: added the JFR flags for $PERF_FILE (Gradle did not list them)."
	fi
	return 0
}

# exec_client <client args> <gradle run args...>: ask Gradle for the host
# plugin's `run` command (the same init scripts, so JFR and -Xdock:name are in
# the JVM args) and `exec java` with it. Returns only if that is not possible.
exec_client() {
	local cargs_str=$1 a n=0 rc=0 line out java="" wd="" main="" cp="" assert=unknown
	shift
	local -a resolve=(-q devLoaderPrintRun --init-script "$PRINT_RUN_INIT_SCRIPT") jvm=() jvmx=() cargs=()
	[ -f "$PRINT_RUN_INIT_SCRIPT" ] || { warn "--exec: $PRINT_RUN_INIT_SCRIPT is missing; using ./gradlew run."; return 1; }
	for a in "$@"; do # drop "run" and "--args=...": the print task takes the init scripts only
		n=$((n + 1))
		[ "$n" -gt 2 ] && resolve+=("$a")
	done
	out=$(run_gradle "${P_SRC[0]}" "${resolve[@]}") || rc=$?
	while IFS= read -r line; do
		case "$line" in
		DEVLOADER_JAVA=*) java=${line#*=} ;;
		DEVLOADER_WD=*) wd=${line#*=} ;;
		DEVLOADER_MAIN=*) main=${line#*=} ;;
		DEVLOADER_CP=*) cp=${line#*=} ;;
		DEVLOADER_JVMARG=*) jvm+=("${line#*=}") ;;
		DEVLOADER_JVMARG_EXPLICIT=*) jvmx+=("${line#*=}") ;;
		DEVLOADER_ASSERT=*) assert=${line#*=} ;;
		esac
	done <<< "$out"
	if [ "$rc" -ne 0 ] || [ -z "$main" ] || [ "$main" = null ] || [ -z "$cp" ] || [ ! -x "$java" ]; then
		warn "--exec: could not resolve the run command from Gradle (status $rc, main '${main}', classpath $([ -n "$cp" ] && echo set || echo empty), java '${java}'${java:+ $([ -x "$java" ] && echo executable || echo not executable)}); using ./gradlew run."
		return 1
	fi
	say "Resolved run command: ${#jvm[@]} JVM args from Gradle's allJvmArgs, ${#jvmx[@]} from its explicit jvmArgs; run.enableAssertions=$assert"
	EXEC_JVM=(${jvm[@]+"${jvm[@]}"})
	EXEC_JVMX=(${jvmx[@]+"${jvmx[@]}"})
	exec_jvm_finish
	jvm=(${EXEC_JVM[@]+"${EXEC_JVM[@]}"})
	[ -n "$DOCK_ICON" ] && [ -f "$DOCK_ICON" ] && jvm+=("-Xdock:icon=$DOCK_ICON")
	if [ -n "$DOCK_NAME" ]; then
		local have=0
		for a in ${jvm[@]+"${jvm[@]}"}; do case "$a" in -Xdock:name=*) have=1 ;; esac; done
		[ "$have" = 1 ] || jvm+=("-Xdock:name=$DOCK_NAME")
	fi
	read -r -a cargs <<< "$cargs_str"
	[ -d "$wd" ] || wd=${P_SRC[0]}
	cd "$wd" || { warn "--exec: cannot cd to $wd; using ./gradlew run."; return 1; }
	if ! exec_classpath_check "$cp" "$main"; then
		warn "--exec: this process cannot start the client: $EXEC_CHECK_WHY; using ./gradlew run (Gradle starts the client itself)."
		case "$EXEC_CHECK_WHY" in
		UNREADABLE*) warn "If this is macOS privacy, allow $DOCK_NAME (or the app that started it) under System Settings > Privacy & Security > Files and Folders > Documents Folder." ;;
		esac
		return 1
	fi
	notify "Starting ${DOCK_NAME:-RuneLite Dev}"
	progress_done # just before the exec; the window closes on it
	say "Exec: $java ${jvm[*]+${jvm[*]}} -cp <classpath> $main ${cargs[*]}"
	trap - EXIT INT TERM
	CLEANUP_ARMED=0
	if [ -n "$PRINT_EXEC" ]; then
		# The caller (the app's native launcher) runs the JVM in its own process,
		# so the watcher and the "already running" lock follow that process.
		local watch=${DEV_LOADER_WATCH_PID:-$PPID}
		if { printf '%s\0' "${CLIENT_LOG:-}" "$wd" "$java" ${jvm[@]+"${jvm[@]}"} -cp "$cp" "$main" "${cargs[@]}"; } > "$PRINT_EXEC"; then
			printf '%s\n' "$watch" > "$LOCK"
			start_exec_watcher "$watch"
			exit 0
		fi
		trap on_exit EXIT
		trap 'exit 130' INT
		trap 'exit 143' TERM
		CLEANUP_ARMED=1
		warn "--print-exec: could not write $PRINT_EXEC; using ./gradlew run."
		return 1
	fi
	start_exec_watcher
	shopt -s execfail
	if [ -n "$CLIENT_LOG" ]; then
		exec "$java" ${jvm[@]+"${jvm[@]}"} -cp "$cp" "$main" "${cargs[@]}" > "$CLIENT_LOG" 2>&1
	else
		exec "$java" ${jvm[@]+"${jvm[@]}"} -cp "$cp" "$main" "${cargs[@]}"
	fi
	# exec failed: stop the watcher and take the normal path again.
	kill "$EXEC_WATCHER_PID" 2>/dev/null || true
	trap on_exit EXIT
	trap 'exit 130' INT
	trap 'exit 143' TERM
	CLEANUP_ARMED=1
	warn "--exec: could not exec $java; using ./gradlew run."
	return 1
}

launch() {
	local args="--developer-mode" others="" i=1 rc=0
	local -a gradle_args=()
	[ "$CLIENT_DEBUG" = 1 ] && args="$args --debug"
	# Without a RuneLite account session the client cannot pull a synced
	# profile from the cloud over the Hub change, or push that change up.
	[ "$KEEP_SESSION" = 1 ] || args="$args --sessionfile $SESSION_REL"
	while [ "$i" -lt "${#P_NAME[@]}" ]; do
		others="$others, ${P_NAME[$i]}"
		i=$((i + 1))
	done
	SESSION_STAMP=$(date +%Y%m%d-%H%M%S)
	prepare_client_log
	prepare_perf
	gradle_args=(run "--args=$args")
	if [ "$PERF" = 1 ] && [ -n "$PERF_FILE" ]; then
		gradle_args+=(--init-script "$JFR_INIT_SCRIPT" "-PdevLoaderJfrFile=$PERF_FILE")
		if [ "$PERF_LIVE" = 1 ] && [ -n "$PERF_REPO_DIR" ]; then
			gradle_args+=("-PdevLoaderJfrRepo=$PERF_REPO_DIR")
		fi
		say "Perf monitoring on (JFR -> $PERF_FILE; pass --no-perf to disable)."
	elif is_dry; then
		say "  [dry-run] perf monitoring: off"
	fi
	if [ -n "$DOCK_NAME" ] && [ -f "$DOCK_INIT_SCRIPT" ]; then # also read by exec_client's resolve step
		gradle_args+=(--init-script "$DOCK_INIT_SCRIPT" "-PdevLoaderDockName=$DOCK_NAME")
	fi
	[ -n "$CLIENT_LOG" ] && say "Client log: $CLIENT_LOG"
	[ -f "$RL_DIR/credentials.properties" ] ||
		say "Note: no Jagex launcher credentials file. Log in with the client's Jagex account panel, or see the README."
	say "Launching the dev client from ${P_NAME[0]}${others:+ with ${others#, } sideloaded}. Close it to put everything back."
	act "forget any earlier dev session" rm -f "$STATE_DIR/session"
	progress_set building 88 "Starting RuneLite"
	if [ "$EXEC_CLIENT" = 1 ] && ! is_dry; then
		if [ "$PERF_LIVE" = 1 ]; then
			warn "--exec cannot run the live perf view (it needs this process to stay); using ./gradlew run."
		else
			exec_client "$args" "${gradle_args[@]}" # returns only when it could not exec
		fi
	fi
	progress_done # not exec'd (terminal mode, --progress, or the exec fell back): the client starts now
	start_perf_live
	if is_dry; then
		if [ "$PERF" = 1 ]; then
			say "  [dry-run] prune $PERF_DIR (keep newest $PERF_KEEP session-*.jfr and client-*.log)"
		else
			say "  [dry-run] prune $PERF_DIR (keep newest $PERF_KEEP client-*.log)"
		fi
		act "start the dev client" run_gradle "${P_SRC[0]}" "${gradle_args[@]}"
		[ -n "$CLIENT_LOG" ] && say "  [dry-run] redirect client stdout/stderr to $CLIENT_LOG"
	elif [ -n "$CLIENT_LOG" ]; then
		run_gradle "${P_SRC[0]}" "${gradle_args[@]}" > "$CLIENT_LOG" 2>&1 || rc=$?
		[ "$rc" -ne 0 ] && warn "dev client exited with status $rc (see $CLIENT_LOG)"
	else
		run_gradle "${P_SRC[0]}" "${gradle_args[@]}" || rc=$?
	fi
	finish_perf
	return "$rc"
}

arm_cleanup() {
	take_lock
	trap on_exit EXIT
	trap 'exit 130' INT
	trap 'exit 143' TERM
	CLEANUP_ARMED=1
	recover_stale
}

main() {
	local i
	parse_args "$@"
	if [ "$PERF_SUMMARY_MODE" = 1 ]; then
		cmd_perf_summary
		return
	fi
	if [ "$RESTORE" = 1 ]; then
		cmd_restore
		return
	fi
	command -v git >/dev/null 2>&1 || die "git is not installed"
	if [ "$MERGE_ALL" = 1 ]; then
		cmd_merge_all
		return
	fi
	if [ "$INSTALL_ONLY" = 1 ]; then
		install_only
		return
	fi
	if is_dry; then
		runelite_running && say "[dry-run] RuneLite is running: a real run would refuse until it is closed"
		has_leftovers && say "[dry-run] the last session did not finish; a real run restores it first"
	else
		refuse_if_running
		arm_cleanup
		progress_start
	fi
	select_plugins
	notify "Building ${#P_DIR[@]} plugins..."
	for i in "${!P_DIR[@]}"; do sync_plugin "$i"; done
	warn_unmerged
	for i in "${!P_DIR[@]}"; do build_plugin "$i"; done
	remove_loader_jars
	stash_jars
	for i in "${!P_DIR[@]}"; do is_sideloaded "$i" && sideload_plugin "$i"; done
	hub_off "$(IFS=,; printf '%s' "${P_SLUG[*]}")"
	publish_share
	launch
}

# Copies the freshly sideloaded jars to the Windows share. Never fatal: the
# share is a convenience, the local client must still start without it.
publish_share() {
	[ "$PUBLISH_SHARE" = 1 ] || return 0
	[ -d "$SHARE_ROOT" ] || return 0
	if is_dry; then
		say "  [dry-run] publish jars to $SHARE_ROOT/plugins: $PUBLISH_SCRIPT"
		return 0
	fi
	if [ ! -x "$PUBLISH_SCRIPT" ]; then
		warn "share not updated: $PUBLISH_SCRIPT is missing or not executable"
		return 0
	fi
	say "Publishing jars to $SHARE_ROOT/plugins"
	RL_SIDELOAD_DIR="$SIDE_DIR" RL_SHARE_DIR="$SHARE_ROOT/plugins" "$PUBLISH_SCRIPT" ||
		warn "share not updated: $PUBLISH_SCRIPT failed"
	return 0
}

install_only() { # build and copy the jars to stay; no client, no profile changes
	local i
	if ! is_dry; then
		take_lock
		trap on_exit EXIT
		trap 'exit 130' INT
		trap 'exit 143' TERM
		CLEANUP_ARMED=2
	fi
	runelite_running && say "RuneLite is running: the new jars load the next time a dev client starts."
	select_plugins
	for i in "${!P_DIR[@]}"; do sync_plugin "$i"; done
	for i in "${!P_DIR[@]}"; do build_plugin "$i"; done
	stash_jars
	for i in "${!P_DIR[@]}"; do is_sideloaded "$i" && sideload_plugin "$i"; done
	[ -n "$BACKUP_DIR" ] && say "Earlier jars are in $BACKUP_DIR/sideloaded-plugins"
	publish_share
	return 0
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
	main "$@"
fi
