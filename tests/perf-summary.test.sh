#!/usr/bin/env bash
#
# Tests for scripts/perf-summary.sh, scripts/perf/JfrSummary.java and
# scripts/perf/JfrLive.java using the recorded JFR fixture and a short live
# JVM recording.
#
#   bash tests/perf-summary.test.sh

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
SUMMARY="$ROOT/scripts/perf-summary.sh"
LIVE_JAVA="$ROOT/scripts/perf/JfrLive.java"
JFR_INIT="$ROOT/scripts/perf/jfr-init.gradle"
FIXTURE="$HERE/fixtures/sample-session.jfr"
WORKLOAD_DIR="$HERE/fixtures/workload"

PASSED=0
FAILED=0
CURRENT=""

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }

check() {
	local what=$1
	shift
	if "$@"; then return 0; fi
	fail "$CURRENT: $what"
}

contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }
lacks() { case "$1" in *"$2"*) printf '      unexpected: %s\n' "$2"; return 1 ;; esac; return 0; }

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/perf-summary-test.XXXXXX")"
	export DEV_LOADER_PERF_DIR="$T/.perf"
}

teardown() { rm -rf "$T"; }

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

test_fixture_summary_reports_all_metrics() {
	local out
	out=$(bash "$SUMMARY" "$FIXTURE" 2>&1)
	check "exit 0" [ $? = 0 ]
	check "header" contains "$out" "=== Dev Loader Perf Summary ==="
	check "reuses PERFORMANCE.md budgets" contains "$out" "client thread <1.0 ms avg / <5.0 ms max per tick | overlay <0.5 ms p95 | EDT stall >100 ms"
	check "GC pause line" contains "$out" "GC pauses :"
	check "combatvitals bucket" contains "$out" "com.vinnyvangogh.combatvitals"
	check "gim bucket" contains "$out" "com.vinnyvangogh.gim"
	check "other bucket" contains "$out" "other (RuneLite/game/3p)"
	check "alloc rate shown" contains "$out" "MB/s"
	check "top hot method for combatvitals" contains "$out" "CombatVitalsOverlay.render"
	check "second hot method for combatvitals" contains "$out" "CombatVitalsOverlay.buildSnapshot"
	check "top hot method for gim" contains "$out" "GroupPanel.refreshMembers"
	check "top hot method for other" contains "$out" "net.runelite.client.plugins.gpu.GpuPlugin.draw"
	check "other code package breakdown" contains "$out" "net.runelite.client.plugins.gpu"
	check "blocking EDT stall reported" contains "$out" "[sleep"
	check "blocking EDT stall top plugin frame" contains "$out" "VitalsPanel.blockingSync"
	check "CPU-burst EDT stall reported" contains "$out" "[cpu-burst"
	check "CPU-burst EDT stall top plugin frame" contains "$out" "VitalsPanel.rebuildAll"
	check "verdict flags over budget" contains "$out" "Budget verdict: OVER BUDGET"
}

test_threshold_and_top_options() {
	local out
	out=$(bash "$SUMMARY" "$FIXTURE" --edt-stall-ms 500 --top 1 2>&1)
	check "custom stall header" contains "$out" "EDT stalls (>500 ms):"
	check "stalls under 500ms excluded" lacks "$out" "[sleep"
	check "top 1 hides #2 method" lacks "$out" "2. "
}

test_latest_picks_newest_recording() {
	mkdir -p "$DEV_LOADER_PERF_DIR"
	cp "$FIXTURE" "$DEV_LOADER_PERF_DIR/session-older.jfr"
	sleep 1
	cp "$FIXTURE" "$DEV_LOADER_PERF_DIR/session-newer.jfr"
	local out
	out=$(bash "$SUMMARY" 2>&1)
	check "picked newest recording" contains "$out" "Recording : session-newer.jfr"
}

test_errors_when_jfr_missing_or_no_recordings() {
	local out rc
	out=$(bash "$SUMMARY" 2>&1)
	rc=$?
	check "non-zero without recordings" [ "$rc" != 0 ]
	check "says no recordings" contains "$out" "no .jfr recordings found"

	out=$(DEV_LOADER_JFR=/nonexistent/jfr bash "$SUMMARY" "$FIXTURE" 2>&1)
	rc=$?
	check "non-zero when jfr missing" [ "$rc" != 0 ]
	check "says jfr unavailable" contains "$out" "Java Flight Recorder (jfr) is not available"
}

test_live_stream_emits_per_plugin_cpu_line() {
	local cls="$T/cls" repo="$T/jfr-repo" jfr="$T/live.jfr" live_out="$T/live.log"
	mkdir -p "$cls" "$repo"
	javac -g -d "$cls" \
		"$WORKLOAD_DIR/com/vinnyvangogh/combatvitals/CombatVitalsOverlay.java" \
		"$WORKLOAD_DIR/com/vinnyvangogh/combatvitals/ui/VitalsPanel.java" \
		"$WORKLOAD_DIR/com/vinnyvangogh/gim/GroupPanel.java" \
		"$WORKLOAD_DIR/net/runelite/client/plugins/gpu/GpuPlugin.java" || { fail "javac workload"; return; }

	java -Djava.io.tmpdir="$T" \
		-XX:FlightRecorderOptions="stackdepth=128,repository=$repo" \
		-XX:StartFlightRecording="dumponexit=true,filename=$jfr,settings=profile,disk=true,maxsize=64m,flush-interval=1s" \
		-cp "$cls" net.runelite.client.plugins.gpu.GpuPlugin 5 >/dev/null 2>&1 &
	local app_pid=$!

	java "$LIVE_JAVA" "$repo" --interval 1 > "$live_out" 2>&1 &
	local live_pid=$!

	wait "$app_pid"
	sleep 1
	kill "$live_pid" 2>/dev/null || true
	wait "$live_pid" 2>/dev/null || true

	local out summary_out
	out=$(cat "$live_out")
	check "emitted live perf line" contains "$out" "perf live (1s"
	check "live line includes plugin share" contains "$out" "%"
	check "dumped jfr on exit" [ -s "$jfr" ]
	summary_out=$(bash "$SUMMARY" "$jfr" 2>&1)
	check "exit jfr summarizes cleanly" contains "$summary_out" "com.vinnyvangogh.combatvitals"
}

test_jfr_init_gradle_warns_when_no_run_task_attached() {
	local groovy_jar="" gbin link ghome
	if ! command -v gradle >/dev/null 2>&1; then
		printf '    (skipped: gradle not installed)\n'
		return 0
	fi
	gbin=$(command -v gradle)
	while [ -L "$gbin" ]; do
		link=$(readlink "$gbin")
		case "$link" in
		/*) gbin=$link ;;
		*) gbin="$(dirname "$gbin")/$link" ;;
		esac
	done
	ghome=$(cd "$(dirname "$gbin")/.." && pwd)
	for groovy_jar in "$ghome"/libexec/lib/groovy-[0-9]*.jar "$ghome"/lib/groovy-[0-9]*.jar; do
		[ -f "$groovy_jar" ] && break
		groovy_jar=""
	done
	if [ -z "$groovy_jar" ]; then
		fail "groovy jar not found under gradle install ($ghome)"
		return 0
	fi
	local stub_dir="$T/gradle-stubs" out
	mkdir -p "$stub_dir/org/gradle/api/tasks"
	cat > "$stub_dir/org/gradle/api/JavaVersion.java" <<'JAVA'
package org.gradle.api;
public class JavaVersion {
	public static JavaVersion current() { return new JavaVersion(); }
	public String getMajorVersion() { return "21"; }
}
JAVA
	cat > "$stub_dir/org/gradle/api/tasks/JavaExec.java" <<'JAVA'
package org.gradle.api.tasks;
import java.util.*;
public class JavaExec {
	public String name;
	public String path;
	public List<String> args = new ArrayList<>();
	public JavaExec(String name) { this.name = name; this.path = ":" + name; }
	public void jvmArgs(Object... a) { for (Object o : a) args.add(String.valueOf(o)); }
}
JAVA
	javac -d "$stub_dir" \
		"$stub_dir/org/gradle/api/JavaVersion.java" \
		"$stub_dir/org/gradle/api/tasks/JavaExec.java" || { fail "javac gradle stubs"; return; }

	cat > "$T/run-init-test.groovy" <<'GROOVY'
import org.gradle.api.tasks.JavaExec

class PlainTask {
	String name
	String path
	PlainTask(String name) { this.name = name; this.path = ":" + name }
}

class FakeTaskCollection {
	List tasks
	FakeTaskCollection(List tasks) { this.tasks = tasks }
	Set getNames() { tasks.collect { it.name } as Set }
	FakeTaskCollection withType(Class c) { new FakeTaskCollection(tasks.findAll { c.isInstance(it) }) }
	FakeTaskCollection matching(Closure pred) { new FakeTaskCollection(tasks.findAll(pred)) }
	void configureEach(Closure action) { tasks.each(action) }
	def findByName(String n) { tasks.find { it.name == n } }
}

def runCase = { String label, List allTasks, List executedTasks, Map props ->
	def warnings = []
	def proj = [
		path: ':',
		tasks: new FakeTaskCollection(allTasks),
		findProperty: { k -> props[k] },
		logger: [warn: { msg -> warnings << msg.toString() }],
	]
	proj.allprojects = { Closure c -> c.call(proj) }
	def evalHooks = []
	def graphHooks = []
	def gradleObj = [
		startParameter: [projectProperties: props],
		rootProject: proj,
		projectsEvaluated: { Closure c -> evalHooks << c },
		taskGraph: [whenReady: { Closure c -> graphHooks << c }],
	]
	def binding = new Binding([gradle: gradleObj])
	def shell = new GroovyShell(this.class.classLoader, binding)
	shell.evaluate(new File(args[0]))
	evalHooks.each { it.call(gradleObj) }
	def tg = [hasTask: { t -> executedTasks.contains(t) }]
	graphHooks.each { it.call(tg) }
	println "CASE:${label}:WARNINGS=${warnings.join(' | ')}"
	allTasks.findAll { it instanceof JavaExec }.each { JavaExec je ->
		println "CASE:${label}:JVMARGS:${je.name}=${je.args.join(' ')}"
	}
}

def plainRun = new PlainTask('run')
runCase('non-javaexec', [plainRun], [plainRun], [devLoaderJfrFile: '/tmp/a.jfr'])

def runClient = new JavaExec('runClient')
runCase('other-javaexec', [runClient], [runClient], [devLoaderJfrFile: '/tmp/b.jfr'])

def javaRun = new JavaExec('run')
runCase('ok-javaexec', [javaRun], [javaRun], [devLoaderJfrFile: '/tmp/c.jfr'])

def unscheduledRun = new JavaExec('run')
def buildTask = new PlainTask('build')
runCase('unscheduled-javaexec', [unscheduledRun, buildTask], [buildTask], [devLoaderJfrFile: '/tmp/d.jfr'])

def noPropRun = new PlainTask('run')
runCase('no-prop', [noPropRun], [noPropRun], [:])
GROOVY

	out=$(java -cp "$stub_dir:$groovy_jar" groovy.ui.GroovyMain "$T/run-init-test.groovy" "$JFR_INIT" 2>&1)
	check "non-JavaExec run warns" contains "$out" "CASE:non-javaexec:WARNINGS=WARNING [dev-loader jfr-init.gradle]: JFR recording flags were NOT attached"
	check "mentions non-JavaExec run task" contains "$out" "none of which is a JavaExec task"
	check "missing run task warns" contains "$out" "CASE:other-javaexec:WARNINGS=WARNING [dev-loader jfr-init.gradle]: JFR recording flags were NOT attached"
	check "names other JavaExec task" contains "$out" ":runClient"
	check "JavaExec run attaches JFR flags" contains "$out" "CASE:ok-javaexec:JVMARGS:run=-XX:FlightRecorderOptions=stackdepth=128 -XX:StartFlightRecording="
	check "JavaExec run emits no warning" contains "$out" "CASE:ok-javaexec:WARNINGS="
	check "JavaExec run warning is empty" lacks "$out" "CASE:ok-javaexec:WARNINGS=WARNING"
	check "unscheduled JavaExec run warns" contains "$out" "CASE:unscheduled-javaexec:WARNINGS=WARNING [dev-loader jfr-init.gradle]: JFR recording flags were NOT attached"
	check "unscheduled message names :run" contains "$out" "JavaExec 'run' task(s) :run did not run in this build"
	check "no-prop emits no warning" lacks "$out" "CASE:no-prop:WARNINGS=WARNING"
}

TESTS=${ONLY:-$(declare -F | awk '{print $3}' | grep '^test_')}
for t in $TESTS; do run_test "$t"; done
printf '\n%d passed, %d failed checks\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
