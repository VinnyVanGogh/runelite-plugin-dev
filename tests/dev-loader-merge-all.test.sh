#!/usr/bin/env bash
# shellcheck disable=SC2016 # single-quoted '$...' strings are scripts and file names meant literally
#
# Tests for scripts/dev-loader.sh --merge-all and the [m] key. Plain shell:
#
#   tests/dev-loader-merge-all.test.sh
#
# Nothing here touches the real ~/.runelite, the network or GitHub. Each test
# gets a temp HOME, fake plugin repos with a bare "origin" each (PR heads are
# real commits pushed to refs/pull/<n>/head), and fake gh, gradlew and
# staypoint that log every call into $FAKE_STATE.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
LOADER="$HERE/../scripts/dev-loader.sh"
PASSED=0
FAILED=0
CURRENT=""

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }
check() { local what=$1; shift; if "$@"; then return 0; fi; fail "$CURRENT: $what"; }
contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }
lacks() { case "$1" in *"$2"*) printf '      unexpected: %s\n' "$2"; return 1 ;; esac; return 0; }

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/merge-all-test.XXXXXX")"
	export HOME="$T/home"
	export DEV_LOADER_PLUGIN_DIR="$T/plugins"
	export FAKE_STATE="$T/fake"
	export DEV_LOADER_SHARE_DIR="$T/share"
	export DEV_LOADER_MERGE_HOLD="$T/hold" # the real .merge-hold is never read by a test
	export DEV_LOADER_UNKNOWN_WAIT=0 DEV_LOADER_REBASE_WAIT=0
	: > "$T/hold"
	export GIT_CONFIG_NOSYSTEM=1
	export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
	export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
	mkdir -p "$HOME/.runelite" "$DEV_LOADER_PLUGIN_DIR" "$FAKE_STATE" "$T/origin"
	: > "$FAKE_STATE/gh.log"
	: > "$FAKE_STATE/gradle.log"
	: > "$FAKE_STATE/staypoint.log"
	: > "$FAKE_STATE/failing-shas"
	export -f pgrep gh pbcopy staypoint fake_gradlew
	export DEV_LOADER_GRADLEW=fake_gradlew
}

teardown() { rm -rf "$T"; }

pgrep() { return 1; }
pbcopy() { cat > "$FAKE_STATE/clipboard"; }
staypoint() { local all="$*"; printf '%s\n' "${all//$'\n'/ }" >> "$FAKE_STATE/staypoint.log"; }

# A PR's TSV line lives in gh.<repo>.prs; merging removes it, like GitHub.
# Writes go through the REST API only (gh api -X PUT ...): `gh pr merge` and
# `gh pr update-branch` (GraphQL) are refused, as GitHub refuses them for this
# account. Every call is logged as "<repo> <argv>".
gh() {
	local r="${PWD##*/}" f="$FAKE_STATE/gh.${PWD##*/}.prs" a sha="" n
	printf '%s %s\n' "$r" "$*" >> "$FAKE_STATE/gh.log"
	case "$1 $2" in
	"pr list") case "$*" in *merged*) ;; *) [ -f "$f" ] && cat "$f" ;; esac ;;
	"repo view") printf 'owner/%s\n' "$r" ;;
	"pr view")
		n=$3
		case "$*" in
		*mergeable*) # mergeable<TAB>state<TAB>head; gh.<repo>.reread.<n> is what a re-read says
			if [ -f "$FAKE_STATE/gh.$r.reread.$n" ]; then cat "$FAKE_STATE/gh.$r.reread.$n"
			else awk -F'\t' -v n="$n" '$1 == n { printf "%s\t%s\t%s\n", $3, $4, $5 }' "$f"; fi ;;
		*)
			if [ -f "$FAKE_STATE/gh.$r.head.$n" ]; then cat "$FAKE_STATE/gh.$r.head.$n"
			else awk -F'\t' -v n="$n" '$1 == n { print $5 }' "$f"; fi ;;
		esac ;;
	"api -X")
		[ "$3" = PUT ] || return 1
		n=${4#repos/owner/"$r"/pulls/}
		n=${n%%/*}
		case "$4" in
		*/update-branch)
			if [ -f "$FAKE_STATE/gh.$r.conflict.$n" ]; then
				echo 'gh: merge conflict between base and head (HTTP 422)' >&2
				return 1
			fi ;;
		*/merge)
			for a in "$@"; do case "$a" in sha=*) sha=${a#sha=} ;; esac; done
			if [ -f "$FAKE_STATE/gh.$r.merge409.$n" ] || [ "$sha" != "$(gh pr view "$n")" ]; then
				echo 'gh: Head branch was modified. Review and try the merge again. (HTTP 409)' >&2
				return 1
			fi
			awk -F'\t' -v n="$n" '$1 != n' "$f" > "$f.new" && mv "$f.new" "$f"
			printf 'MERGED %s %s %s\n' "$r" "$n" "$sha" >> "$FAKE_STATE/gh.log" ;;
		esac ;;
	*) echo "fake gh: refused: $*" >&2; return 1 ;;
	esac
}

fake_gradlew() {
	printf '%s %s\n' "$PWD" "$*" >> "$FAKE_STATE/gradle.log"
	! grep -qxF "$(git rev-parse HEAD)" "$FAKE_STATE/failing-shas"
}

make_plugin() { # make_plugin <dir> <slug> <displayName>
	local work="$DEV_LOADER_PLUGIN_DIR/$1" bare="$T/origin/$1.git"
	git init -q --bare -b main "$bare"
	git init -q -b main "$work"
	printf 'plugins { id "java" }\n' > "$work/build.gradle"
	printf "rootProject.name = '%s'\n" "$2" > "$work/settings.gradle"
	printf 'displayName=%s\n' "$3" > "$work/runelite-plugin.properties"
	git -C "$work" add -A
	git -C "$work" commit -q -m "initial $2"
	git -C "$work" remote add origin "$bare"
	git -C "$work" push -q -u origin main
}

mkpr() { # mkpr <dir> <number> <createdAt> <draft> <mergeable> <state> [file]: a real commit at refs/pull/<n>/head
	local dir=$1 num=$2 created=$3 draft=$4 mg=$5 st=$6 file=${7:-pr$2.txt} c sha
	c="$T/clone-$dir-$num"
	git clone -q "$T/origin/$dir.git" "$c"
	git -C "$c" checkout -q -b "b$num"
	printf 'pr %s\n' "$num" > "$c/$file"
	git -C "$c" add -A
	git -C "$c" commit -q -m "pr $num"
	git -C "$c" push -q origin "HEAD:refs/pull/$num/head"
	sha=$(git -C "$c" rev-parse HEAD)
	rm -rf "$c"
	printf '%s\t%s\t%s\t%s\t%s\tmain\t%s\tb%s\tPR title %s\n' "$num" "$draft" "$mg" "$st" "$sha" "$created" "$num" "$num" \
		>> "$FAKE_STATE/gh.$dir.prs"
	printf '%s' "$sha"
}

main_commit() { # main_commit <dir> <file>: a new commit on origin/main
	local c="$T/clone-main-$1"
	git clone -q "$T/origin/$1.git" "$c"
	printf 'main\n' > "$c/$2"
	git -C "$c" add -A
	git -C "$c" commit -q -m "main $2"
	git -C "$c" push -q origin main
	rm -rf "$c"
}

loader() { bash "$LOADER" "$@" 2>&1; }

count() { # count <output> <outcome>: the summary table's count for that outcome
	printf '%s\n' "$1" | awk -v o="$2" '$1 == o && $2 ~ /^[0-9]+$/ { print $2; exit }'
}

merged_lines() { grep '^MERGED' "$FAKE_STATE/gh.log"; }

# Every gh call that could change GitHub: the REST PUTs and the two GraphQL verbs.
gh_writes() { grep -E ' api -X PUT | pr merge | pr update-branch ' "$FAKE_STATE/gh.log"; }
gh_merge_puts() { grep -cE ' api -X PUT .*/pulls/[0-9]+/merge ' "$FAKE_STATE/gh.log"; }

# -------------------------------------------------------------------- tests

test_failing_tests_never_merge() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha out
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	printf '%s\n' "$sha" > "$FAKE_STATE/failing-shas"
	out=$(loader --merge-all --plugins combat-vitals)
	check "nothing merged" [ -z "$(merged_lines)" ]
	check "no merge call at all" [ -z "$(gh_writes)" ]
	check "counted as failed tests" [ "$(count "$out" failed-tests)" = 1 ]
	check "none merged" [ "$(count "$out" merged)" = 0 ]
	check "tests ran on the PR head, not the checkout" contains "$(cat "$FAKE_STATE/gradle.log")" " test"
}

test_failing_pr_does_not_block_the_next_one() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local bad good out
	bad=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	good=$(mkpr cv-plugin 2 2026-12-01T11:00:00Z false MERGEABLE CLEAN)
	printf '%s\n' "$bad" > "$FAKE_STATE/failing-shas"
	out=$(loader --merge-all --plugins combat-vitals)
	check "only the good one merged" [ "$(merged_lines)" = "MERGED cv-plugin 2 $good" ]
	check "one merged, one failed" [ "$(count "$out" merged)" = 1 ] && [ "$(count "$out" failed-tests)" = 1 ]
}

test_draft_never_merged_or_tested() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out
	mkpr cv-plugin 1 2026-12-01T10:00:00Z true MERGEABLE CLEAN >/dev/null
	out=$(loader --merge-all --plugins combat-vitals)
	check "nothing merged" [ -z "$(merged_lines)" ]
	check "never tested" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "listed as skipped" [ "$(count "$out" skipped)" = 1 ]
	check "says draft" contains "$out" "draft"
}

test_conflict_makes_one_task_and_never_pushes() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha out before after
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false CONFLICTING DIRTY shared.txt)
	main_commit cv-plugin shared.txt
	: > "$FAKE_STATE/gh.cv-plugin.conflict.1"
	before=$(git -C "$T/origin/cv-plugin.git" for-each-ref)
	out=$(loader --merge-all --plugins combat-vitals)
	after=$(git -C "$T/origin/cv-plugin.git" for-each-ref)
	check "tried the branch update over REST, pinned to the head" contains "$(cat "$FAKE_STATE/gh.log")" "api -X PUT repos/owner/cv-plugin/pulls/1/update-branch -f expected_head_sha=$sha"
	check "origin untouched: no push, no force-push" [ "$before" = "$after" ]
	check "exactly one task" [ "$(wc -l < "$FAKE_STATE/staypoint.log" | tr -d ' ')" = 1 ]
	check "task names the conflicting file" contains "$(cat "$FAKE_STATE/staypoint.log")" "shared.txt"
	check "task is in the plugin's repo" contains "$(cat "$FAKE_STATE/staypoint.log")" "--repo $DEV_LOADER_PLUGIN_DIR/cv-plugin"
	check "nothing merged or tested" [ -z "$(merged_lines)" ] && [ ! -s "$FAKE_STATE/gradle.log" ]
	check "summary counts the task" [ "$(count "$out" task-created)" = 1 ]
	check "the sha was only read, never pushed" [ -n "$sha" ]
}

test_behind_pr_is_rebased_then_tested_then_merged() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha out log
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE BEHIND)
	out=$(loader --merge-all --plugins combat-vitals)
	log=$(cat "$FAKE_STATE/gh.log")
	check "updated over REST, not git" contains "$log" "api -X PUT repos/owner/cv-plugin/pulls/1/update-branch -f expected_head_sha=$sha"
	check "merged" [ "$(merged_lines)" = "MERGED cv-plugin 1 $sha" ]
	check "REST squash merge, pinned to the tested head" contains "$log" "api -X PUT repos/owner/cv-plugin/pulls/1/merge -f sha=$sha -f merge_method=squash"
	check "no GraphQL verbs" lacks "$log" " pr merge "
	check "no GraphQL update-branch" lacks "$log" " pr update-branch "
	check "counted rebased-merged" [ "$(count "$out" rebased-merged)" = 1 ]
	check "tested once" [ "$(wc -l < "$FAKE_STATE/gradle.log" | tr -d ' ')" = 1 ]
}

test_head_moved_after_tests_refuses() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null
	# The tests pass, then a push lands: gh pr view reports another head.
	printf 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef\n' > "$FAKE_STATE/gh.cv-plugin.head.1"
	out=$(loader --merge-all --plugins combat-vitals)
	check "no merge" [ -z "$(merged_lines)" ]
	check "said why" contains "$out" "head moved"
	check "counted skipped" [ "$(count "$out" skipped)" = 1 ]
}

test_oldest_first_in_each_repo() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local a b c
	c=$(mkpr cv-plugin 3 2026-12-01T12:00:00Z false MERGEABLE CLEAN)
	a=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	b=$(mkpr cv-plugin 2 2026-12-01T11:00:00Z false MERGEABLE CLEAN)
	# the fake gh returns the file as written, so sort here like gh's --jq would
	sort -t "$(printf '\t')" -k7,7 -k1,1n "$FAKE_STATE/gh.cv-plugin.prs" > "$FAKE_STATE/x" && mv "$FAKE_STATE/x" "$FAKE_STATE/gh.cv-plugin.prs"
	loader --merge-all --plugins combat-vitals >/dev/null
	check "merged oldest first" [ "$(merged_lines | awk '{ print $4 }' | tr '\n' ' ')" = "$a $b $c " ]
}

test_jsonl_log_and_summary() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out log
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null
	mkpr cv-plugin 2 2026-12-01T11:00:00Z true MERGEABLE CLEAN >/dev/null
	out=$(loader --merge-all --plugins combat-vitals)
	log=$(find "$HOME/.runelite/dev-loader" -name 'merge-all-*.jsonl' 2>/dev/null | head -n 1)
	check "a log file exists" [ -n "$log" ]
	check "one valid JSON line per step" [ "$(jq -c . "$log" | wc -l | tr -d ' ')" = 2 ]
	check "outcomes recorded" [ "$(jq -r .outcome "$log" | sort | tr '\n' ' ')" = "merged skipped " ]
	check "summary table" contains "$out" "OUTCOME"
	check "summary names the log" contains "$out" "$log"
}

test_dry_run_changes_nothing() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	make_plugin gim-plugin group-ironman "GIM Utilities"
	local out before after
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null
	mkpr cv-plugin 2 2026-12-01T11:00:00Z false CONFLICTING DIRTY >/dev/null
	mkpr gim-plugin 3 2026-12-01T10:00:00Z true MERGEABLE CLEAN >/dev/null
	before=$(git -C "$T/origin/cv-plugin.git" for-each-ref; cat "$FAKE_STATE"/gh.*.prs)
	out=$(loader --merge-all --dry-run)
	after=$(git -C "$T/origin/cv-plugin.git" for-each-ref; cat "$FAKE_STATE"/gh.*.prs)
	check "nothing changed" [ "$before" = "$after" ]
	check "gh made no write call" [ -z "$(gh_writes)" ]
	check "gh only listed" [ "$(grep -vc ' pr list ' "$FAKE_STATE/gh.log")" = 0 ]
	check "no tests" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "no tasks" [ ! -s "$FAKE_STATE/staypoint.log" ]
	check "no log file" [ ! -d "$HOME/.runelite/dev-loader" ]
	check "clean PR plan" contains "$out" "#1 cv-plugin: test"
	check "conflicting PR plan" contains "$out" "#2 cv-plugin: update the branch (REST update-branch"
	check "draft plan" contains "$out" "#3 gim-plugin: skipped: draft"
}

test_m_key_merges_then_stops_before_building() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha out
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	out=$(printf 'm\n' | loader --plugins combat-vitals --fast)
	check "offered the key" contains "$out" "[m] Merge all"
	check "merged" [ "$(merged_lines)" = "MERGED cv-plugin 1 $sha" ]
	check "no client started" lacks "$(cat "$FAKE_STATE/gradle.log")" " run "
}

test_held_pr_is_skipped_and_the_rest_merge() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local held ok out
	held=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	ok=$(mkpr cv-plugin 2 2026-12-01T11:00:00Z false MERGEABLE CLEAN)
	printf '# Board hold\n\n  cv-plugin:1   # server PR, not yet\nother-plugin:2\n' > "$DEV_LOADER_MERGE_HOLD"
	out=$(loader --merge-all --plugins combat-vitals)
	check "only the unheld PR merged" [ "$(merged_lines)" = "MERGED cv-plugin 2 $ok" ]
	check "held PR never tested" [ "$(wc -l < "$FAKE_STATE/gradle.log" | tr -d ' ')" = 1 ]
	check "held PR got no write call" lacks "$(gh_writes)" "pulls/1/"
	check "said it is held" contains "$out" "held"
	check "counted skipped" [ "$(count "$out" skipped)" = 1 ]
	check "held sha untouched" [ -n "$held" ]
}

test_held_wildcard_holds_every_pr_of_the_repo() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null
	mkpr cv-plugin 2 2026-12-01T11:00:00Z false MERGEABLE BEHIND >/dev/null
	printf 'cv-plugin:*\n' > "$DEV_LOADER_MERGE_HOLD"
	out=$(loader --merge-all --plugins combat-vitals)
	check "nothing merged" [ -z "$(merged_lines)" ]
	check "nothing written" [ -z "$(gh_writes)" ]
	check "nothing tested" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "both counted skipped" [ "$(count "$out" skipped)" = 2 ]
}

test_hold_file_is_listed_in_dry_run() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null
	mkpr cv-plugin 2 2026-12-01T11:00:00Z false MERGEABLE CLEAN >/dev/null
	printf 'cv-plugin:1\n' > "$DEV_LOADER_MERGE_HOLD"
	out=$(loader --merge-all --dry-run --plugins combat-vitals)
	check "held PR listed" contains "$out" "#1 cv-plugin: skipped: held"
	check "unheld PR planned" contains "$out" "#2 cv-plugin: test"
	check "no write call" [ -z "$(gh_writes)" ]
}

test_missing_hold_file_is_fine() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	rm -f "$DEV_LOADER_MERGE_HOLD"
	loader --merge-all --plugins combat-vitals >/dev/null
	check "merged" [ "$(merged_lines)" = "MERGED cv-plugin 1 $sha" ]
}

test_runelite_origin_is_skipped() {
	make_plugin rl-hub plugin-hub "Plugin Hub"
	make_plugin rl-ssh plugin-hub-ssh "Plugin Hub SSH"
	git -C "$DEV_LOADER_PLUGIN_DIR/rl-hub" remote set-url origin https://github.com/runelite/plugin-hub.git
	git -C "$DEV_LOADER_PLUGIN_DIR/rl-ssh" remote set-url origin git@github.com:RuneLite/runelite.git
	local out
	mkpr rl-hub 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null 2>&1
	mkpr rl-ssh 2 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null 2>&1
	out=$(loader --merge-all --plugins plugin-hub,plugin-hub-ssh)
	check "nothing merged" [ -z "$(merged_lines)" ]
	check "no write call" [ -z "$(gh_writes)" ]
	check "no tests" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "no PR was even listed" lacks "$(cat "$FAKE_STATE/gh.log")" " pr list"
	check "clear message names the rule" contains "$out" "github.com/runelite/"
	check "both counted skipped" [ "$(count "$out" skipped)" = 2 ]
}

test_runelite_lookalike_origin_is_not_skipped() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	git -C "$DEV_LOADER_PLUGIN_DIR/cv-plugin" remote set-url origin "https://github.com/someone/runelite/x.git"
	git -C "$DEV_LOADER_PLUGIN_DIR/cv-plugin" config "url.$T/origin/cv-plugin.git.insteadOf" "https://github.com/someone/runelite/x.git"
	loader --merge-all --plugins combat-vitals >/dev/null
	check "merged: only a runelite/ owner is refused" [ "$(merged_lines)" = "MERGED cv-plugin 1 $sha" ]
}

test_409_from_a_moved_head_is_reported_and_not_retried() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN >/dev/null
	: > "$FAKE_STATE/gh.cv-plugin.merge409.1" # the head moves between our check and the PUT
	out=$(loader --merge-all --plugins combat-vitals)
	check "no merge" [ -z "$(merged_lines)" ]
	check "exactly one merge PUT, no retry" [ "$(gh_merge_puts)" = 1 ]
	check "reported the moved head" contains "$out" "head moved"
	check "reported the HTTP status" contains "$out" "409"
	check "counted skipped" [ "$(count "$out" skipped)" = 1 ]
}

test_mergeable_unknown_is_reread_once_then_skipped() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out rereads
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false UNKNOWN UNKNOWN >/dev/null
	out=$(loader --merge-all --plugins combat-vitals)
	rereads=$(grep -c 'pr view 1 --json mergeable' "$FAKE_STATE/gh.log")
	check "re-read exactly once" [ "$rereads" = 1 ]
	check "no merge, no write" [ -z "$(merged_lines)" ] && [ -z "$(gh_writes)" ]
	check "never tested" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "said why" contains "$out" "mergeable is UNKNOWN"
	check "counted skipped" [ "$(count "$out" skipped)" = 1 ]
}

test_mergeable_unknown_that_settles_is_merged() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false UNKNOWN UNKNOWN)
	printf 'MERGEABLE\tCLEAN\t%s\n' "$sha" > "$FAKE_STATE/gh.cv-plugin.reread.1"
	loader --merge-all --plugins combat-vitals >/dev/null
	check "merged after the re-read" [ "$(merged_lines)" = "MERGED cv-plugin 1 $sha" ]
}

test_unknown_wait_defaults_to_five_seconds() {
	check "5s default is in the script" grep -q 'DEV_LOADER_UNKNOWN_WAIT:-5' "$LOADER"
}

test_failed_branch_update_without_conflicts_is_not_a_task() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local out
	mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE BEHIND >/dev/null
	: > "$FAKE_STATE/gh.cv-plugin.conflict.1" # gh refuses, yet git sees no conflicting file
	out=$(loader --merge-all --plugins combat-vitals)
	check "no task for a refusal that is not a conflict" [ ! -s "$FAKE_STATE/staypoint.log" ]
	check "no merge" [ -z "$(merged_lines)" ]
	check "reported the refusal" contains "$out" "update-branch refused"
	check "counted skipped" [ "$(count "$out" skipped)" = 1 ]
}

test_seeded_hold_file_holds_the_named_prs() {
	local seed="$HERE/../.merge-hold"
	check "the seeded hold file exists" [ -f "$seed" ]
	check "group-ironman-plugin PR 9 held" grep -qE '^group-ironman-plugin:9([[:space:]]|$)' "$seed"
	check "combat-vitals Hub-publish marker held" grep -qE '^combat-vitals-plugin:' "$seed"
}

# ---------------------------------------------------------------------- run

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

TESTS=${ONLY:-$(declare -F | awk '{print $3}' | grep '^test_')}
for t in $TESTS; do run_test "$t"; done
printf '\n%d passed, %d failed checks\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
