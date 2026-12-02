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
gh() {
	local r="${PWD##*/}" f="$FAKE_STATE/gh.${PWD##*/}.prs" a sha="" prev=""
	printf '%s %s\n' "$r" "$*" >> "$FAKE_STATE/gh.log"
	case "$1 $2" in
	"pr list") case "$*" in *merged*) ;; *) [ -f "$f" ] && cat "$f" ;; esac ;;
	"pr view")
		if [ -f "$FAKE_STATE/gh.$r.head.$3" ]; then cat "$FAKE_STATE/gh.$r.head.$3"
		else awk -F'\t' -v n="$3" '$1 == n { print $5 }' "$f"; fi ;;
	"pr update-branch") [ ! -f "$FAKE_STATE/gh.$r.conflict.$3" ] ;;
	"pr merge")
		for a in "$@"; do [ "$prev" = --match-head-commit ] && sha=$a; prev=$a; done
		[ "$sha" = "$(gh pr view "$3")" ] || return 1
		awk -F'\t' -v n="$3" '$1 != n' "$f" > "$f.new" && mv "$f.new" "$f"
		printf 'MERGED %s %s %s\n' "$r" "$3" "$sha" >> "$FAKE_STATE/gh.log" ;;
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

# -------------------------------------------------------------------- tests

test_failing_tests_never_merge() {
	make_plugin cv-plugin combat-vitals "Combat Vitals"
	local sha out
	sha=$(mkpr cv-plugin 1 2026-12-01T10:00:00Z false MERGEABLE CLEAN)
	printf '%s\n' "$sha" > "$FAKE_STATE/failing-shas"
	out=$(loader --merge-all --plugins combat-vitals)
	check "nothing merged" [ -z "$(merged_lines)" ]
	check "no merge call at all" lacks "$(cat "$FAKE_STATE/gh.log")" "pr merge"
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
	check "tried the rebase" contains "$(cat "$FAKE_STATE/gh.log")" "update-branch 1 --rebase"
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
	check "rebased with gh, not git" contains "$log" "update-branch 1 --rebase"
	check "merged" [ "$(merged_lines)" = "MERGED cv-plugin 1 $sha" ]
	check "squash, pinned to the tested head" contains "$log" "pr merge 1 --squash --match-head-commit $sha"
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
	log=$(ls "$HOME/.runelite/dev-loader"/merge-all-*.jsonl 2>/dev/null | head -n 1)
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
	check "gh only listed" [ "$(grep -v ' pr list ' "$FAKE_STATE/gh.log" | wc -l | tr -d ' ')" = 0 ]
	check "no tests" [ ! -s "$FAKE_STATE/gradle.log" ]
	check "no tasks" [ ! -s "$FAKE_STATE/staypoint.log" ]
	check "no log file" [ ! -d "$HOME/.runelite/dev-loader" ]
	check "clean PR plan" contains "$out" "#1 cv-plugin: test"
	check "conflicting PR plan" contains "$out" "#2 cv-plugin: gh pr update-branch --rebase"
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
