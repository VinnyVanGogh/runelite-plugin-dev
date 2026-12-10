#!/usr/bin/env bash
#
# End-to-end test of the template: scaffold a throwaway plugin, build it,
# run preflight, then break each Hub rule on purpose and prove the build
# catches it. Never touches ~/Documents/dev/runelite_plugins.
#
#   scripts/test-template.sh            # uses $TMPDIR
#
# Needs network the first time (Gradle resolves runelite-client); after that
# the Gradle cache is enough. RUNELITE_VERSION pins the client so the test does
# not depend on repo.runelite.net being reachable.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/rl-template-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
PLUGIN="$WORK/template-check-plugin"
VERSION="${RUNELITE_VERSION:-1.13.6}"
FAILURES=0

ok()   { printf '  ok    %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; FAILURES=$((FAILURES + 1)); }

printf 'scaffolding into %s\n' "$PLUGIN"
"$HERE/new-plugin.sh" "Template Check" --dir "$PLUGIN" --author "Template Test" \
	--with overlay,stats,pure-logic,storage,report-bug --runelite "$VERSION" --no-git >"$WORK/scaffold.log" 2>&1 \
	|| { cat "$WORK/scaffold.log"; exit 1; }
git -C "$PLUGIN" init -q
git -C "$PLUGIN" add -A

gradle_build() { (cd "$PLUGIN" && ./gradlew build --no-daemon --console=plain) >"$WORK/build.log" 2>&1; }

if gradle_build; then ok "fresh scaffold builds green"; else bad "fresh scaffold build"; tail -40 "$WORK/build.log"; fi

for f in tools/tokens.py tools/hub_ready.py SETUP.md SCENARIOS.md src/test/java/com/templatetest/templatecheck/HubRulesTest.java \
	src/test/java/com/templatetest/templatecheck/scenarios/ScenarioHarnessTest.java \
	src/test/resources/scenarios/01-bank-visit.json \
	gradle/perf.gradle docs/PERFORMANCE.md src/main/java/com/templatetest/templatecheck/PerfProbe.java \
	src/test/java/com/templatetest/templatecheck/PerfKitTest.java; do
	[ -e "$PLUGIN/$f" ] && ok "scaffold ships $f" || bad "scaffold is missing $f"
done

if (cd "$PLUGIN" && python3 tools/tokens.py --check) >"$WORK/tokens.log" 2>&1; then
	ok "token budget check passes: $(tail -1 "$WORK/tokens.log")"
else
	bad "token budget check"; cat "$WORK/tokens.log"
fi

# preflight fails on the 1x1 placeholder icon by design; everything else must pass.
(cd "$PLUGIN" && scripts/preflight.sh) >"$WORK/preflight.log" 2>&1 || true
if grep -q 'FAIL' "$WORK/preflight.log" && ! grep 'FAIL' "$WORK/preflight.log" | grep -vq 'placeholder'; then
	ok "preflight: only the placeholder icon fails"
else
	bad "preflight on a fresh scaffold"; cat "$WORK/preflight.log"
fi

# Each violation must fail BOTH the build (HubRulesTest) and preflight.
MAIN="$PLUGIN/src/main/java/com/templatetest/templatecheck"
violate() {
	local name="$1" body="$2"
	cat >"$MAIN/Violation.java" <<JAVA
package com.templatetest.templatecheck;

class Violation
{
$body
}
JAVA
	if gradle_build; then bad "$name: build stayed green"; else
		grep -q 'HubRulesTest' "$WORK/build.log" && ok "$name: build fails in HubRulesTest" \
			|| { bad "$name: build failed for another reason"; tail -30 "$WORK/build.log"; }
	fi
	if (cd "$PLUGIN" && scripts/preflight.sh) >"$WORK/preflight.log" 2>&1; then
		bad "$name: preflight passed"
	else
		grep -q 'Violation.java' "$WORK/preflight.log" && ok "$name: preflight names the file" \
			|| bad "$name: preflight did not point at Violation.java"
	fi
	rm -f "$MAIN/Violation.java"
}

violate "java.io.File" '	java.io.File dir() { return new java.io.File("x"); }'
violate "getResource(" '	java.net.URL icon() { return getClass().getResource("/icon.png"); }'
violate "RUNELITE_DIR" '	Object dir() { return net.runelite.client.RuneLite.RUNELITE_DIR; }'

printf '\n'
if [ "$FAILURES" -gt 0 ]; then printf '%d failed\n' "$FAILURES"; exit 1; fi
printf 'template test passed\n'
