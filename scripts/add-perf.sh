#!/usr/bin/env bash
#
# Adds the shared performance kit to a plugin, new or existing. Idempotent:
# running it twice changes nothing the second time.
#
#   scripts/add-perf.sh PLUGIN_DIR [--slug S] [--name "Display Name"]
#
# new-plugin.sh calls this on every scaffold, so a new plugin and a retrofitted
# one get the same files from the same source (template/perf).
#
# What it writes:
#   src/main/java/<pkg>/PerfProbe.java       inert unless the dev monitor installs a sink
#   src/test/java/<pkg>/Perf*.java           monitor, watchdog, budgets, report, CI harness, kit tests
#   gradle/perf.gradle                       runLowEnd, perfTest, perfReport
#   docs/PERFORMANCE.md                      how to use it
# What it edits:
#   build.gradle        one line: apply from: 'gradle/perf.gradle'
#   <Name>PluginTest    loads PerfMonitorPlugin next to the plugin
#   .gitignore          .perf/
#   .github/workflows/build.yml   a perfReport step, when the file exists
#
# It never edits plugin source. Instrumenting the heavy paths with PerfProbe
# calls, and writing the *PerfTest tests, is the plugin's own work; see
# docs/PERFORMANCE.md.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT="$(dirname "$HERE")/template/perf"

die() { printf 'error: %s\n' "$1" >&2; exit 1; }
say() { printf '  %s\n' "$1"; }

TARGET="${1:-}"
[ -d "$TARGET" ] || die "usage: add-perf.sh PLUGIN_DIR [--slug S] [--name \"Display Name\"]"
shift
SLUG=""
NAME=""
while [ $# -gt 0 ]; do
	case "$1" in
		--slug) SLUG="$2"; shift 2 ;;
		--name) NAME="$2"; shift 2 ;;
		*) die "unknown option: $1" ;;
	esac
done

cd "$TARGET"
[ -f build.gradle ] || die "no build.gradle in $TARGET"

# ---------------------------------------------------------- what is this plugin

LAUNCHER="$(find src/test/java -name '*PluginTest.java' 2>/dev/null | head -1)"
[ -n "$LAUNCHER" ] || die "no *PluginTest.java launcher under src/test/java: the perf monitor is loaded from it. Add one like template/core's, then re-run."
PKG="$(sed -n 's/^package \(.*\);/\1/p' "$LAUNCHER" | head -1)"
PKGPATH="$(printf '%s' "$PKG" | tr '.' '/')"
CLASS_PREFIX="$(basename "$LAUNCHER" .java)"
CLASS_PREFIX="${CLASS_PREFIX%PluginTest}"

if [ -z "$SLUG" ]; then
	SLUG="$(sed -n "s/^rootProject.name *= *['\"]\(.*\)['\"]/\1/p" settings.gradle 2>/dev/null | head -1)"
fi
if [ -z "$NAME" ]; then
	NAME="$(sed -n 's/^displayName=//p' runelite-plugin.properties 2>/dev/null | head -1)"
fi
[ -n "$SLUG" ] || die "cannot work out the slug: pass --slug"
[ -n "$NAME" ] || NAME="$SLUG"
SLUG="${SLUG%-plugin}"

MAIN_DIR="src/main/java/$PKGPATH"
TEST_DIR="src/test/java/$PKGPATH"
[ -d "$MAIN_DIR" ] || die "no $MAIN_DIR: is $PKG the plugin's package?"

render() {
	LC_ALL=C sed \
		-e "s|__PACKAGE__|${PKG}|g" \
		-e "s|__CLASS_PREFIX__|${CLASS_PREFIX}|g" \
		-e "s|__DISPLAY_NAME__|${NAME}|g" \
		-e "s|__SLUG__|${SLUG}|g"
}

# ------------------------------------------------------------------- the files

say "perf kit for $NAME ($PKG, slug $SLUG)"
mkdir -p "$MAIN_DIR" "$TEST_DIR" gradle docs

for f in "$KIT"/main/*.java; do
	render < "$f" > "$MAIN_DIR/$(basename "$f")"
done
for f in "$KIT"/test/*.java; do
	render < "$f" > "$TEST_DIR/$(basename "$f")"
done
render < "$KIT/gradle/perf.gradle" > gradle/perf.gradle
render < "$KIT/docs/PERFORMANCE.md" > docs/PERFORMANCE.md

# ------------------------------------------------------------------ the edits

if ! grep -q "gradle/perf.gradle" build.gradle; then
	printf '\n// Performance tooling: runLowEnd, perfTest, perfReport. Dev and CI only.\napply from: '"'"'gradle/perf.gradle'"'"'\n' >> build.gradle
	say "build.gradle: applied gradle/perf.gradle"
fi

if ! grep -q "PerfMonitorPlugin" "$LAUNCHER"; then
	if grep -q "loadBuiltin(${CLASS_PREFIX}Plugin.class)" "$LAUNCHER"; then
		LC_ALL=C sed -i.bak "s|loadBuiltin(${CLASS_PREFIX}Plugin.class)|loadBuiltin(${CLASS_PREFIX}Plugin.class, PerfMonitorPlugin.class)|" "$LAUNCHER"
		rm -f "$LAUNCHER.bak"
		say "$LAUNCHER: loads PerfMonitorPlugin"
	else
		say "WARNING: $LAUNCHER does not call loadBuiltin(${CLASS_PREFIX}Plugin.class); add PerfMonitorPlugin.class to its loadBuiltin by hand"
	fi
fi

if ! grep -qx '.perf/' .gitignore 2>/dev/null; then
	printf '\n# Performance reports and per-commit history (./gradlew perfReport).\n.perf/\n' >> .gitignore
	say ".gitignore: .perf/"
fi

WORKFLOW=".github/workflows/build.yml"
# Appended only when the file ends in a step at the template's indent; any
# other shape is edited by hand rather than risking broken YAML.
if [ -f "$WORKFLOW" ] && ! grep -q perfReport "$WORKFLOW"; then
	if [ -n "$(tail -c1 "$WORKFLOW")" ]; then printf '\n' >> "$WORKFLOW"; fi
	if tail -n1 "$WORKFLOW" | grep -q '^      - run: '; then
		printf '      - run: ./gradlew perfReport --no-daemon\n        if: always()\n' >> "$WORKFLOW"
		say "$WORKFLOW: perfReport step"
	else
		say "NOTE: add './gradlew perfReport' to $WORKFLOW by hand"
	fi
fi

say "done. Next: PerfProbe calls in the heavy paths, a *PerfTest per heavy path. See docs/PERFORMANCE.md"
