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
	--with overlay,stats,pure-logic,storage,report-bug,panel --runelite "$VERSION" --no-git >"$WORK/scaffold.log" 2>&1 \
	|| { cat "$WORK/scaffold.log"; exit 1; }
git -C "$PLUGIN" init -q
git -C "$PLUGIN" add -A

gradle_build() { (cd "$PLUGIN" && ./gradlew build --no-daemon --console=plain) >"$WORK/build.log" 2>&1; }

if gradle_build; then ok "fresh scaffold builds green"; else bad "fresh scaffold build"; tail -40 "$WORK/build.log"; fi

for f in tools/tokens.py tools/hub_ready.py SETUP.md SCENARIOS.md src/test/java/com/templatetest/templatecheck/HubRulesTest.java \
	src/test/java/com/templatetest/templatecheck/scenarios/ScenarioHarnessTest.java \
	src/test/resources/scenarios/01-bank-visit.json \
	src/main/java/com/templatetest/templatecheck/TemplateCheckPanel.java \
	src/main/java/com/templatetest/templatecheck/TemplateCheckSidebarButton.java \
	src/test/java/com/templatetest/templatecheck/TemplateCheckSidebarButtonTest.java \
	gradle/perf.gradle docs/PERFORMANCE.md src/main/java/com/templatetest/templatecheck/PerfProbe.java \
	src/test/java/com/templatetest/templatecheck/PerfKitTest.java; do
	[ -e "$PLUGIN/$f" ] && ok "scaffold ships $f" || bad "scaffold is missing $f"
done

if python3 - "$PLUGIN" <<'PY'
import os, sys
repo = sys.argv[1]
sys.path.insert(0, os.path.join(repo, "tools"))
import hub_ready
keys, groups = hub_ready.config_keys(repo)
assert "sidebarPosition" not in keys, f"sidebarPosition must not be a @ConfigGroup key: {keys}"
named = hub_ready.named_keys(open(os.path.join(repo, "README.md")).read(), groups)
assert "sidebarPosition" not in named, f"sidebarPosition must not be in README.md: {named}"
problems = hub_ready.check_config(repo)
assert not problems, f"hub_ready config check failed: {problems}"
PY
then
	ok "hub_ready config check passes and there is no sidebarPosition setting"
else
	bad "hub_ready config check / sidebarPosition absent"
fi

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

# Stock-styled overlays (Board 2026-12-10): OverlayRulesTest fails the build,
# preflight warns (a WARN, so it still exits 0) and names the file.
violate_overlay() {
	local name="$1" body="$2" expect_build="$3"
	cat >"$MAIN/Violation.java" <<JAVA
package com.templatetest.templatecheck;

class Violation
{
$body
}
JAVA
	if gradle_build; then
		[ "$expect_build" = "pass" ] && ok "$name: build stays green" || bad "$name: build stayed green"
	else
		if [ "$expect_build" = "fail" ] && grep -q 'OverlayRulesTest' "$WORK/build.log"; then ok "$name: build fails in OverlayRulesTest"
		else bad "$name: unexpected build result"; tail -30 "$WORK/build.log"; fi
	fi
	(cd "$PLUGIN" && scripts/preflight.sh) >"$WORK/preflight.log" 2>&1 || true
	if [ "$expect_build" = "fail" ]; then
		grep 'WARN' "$WORK/preflight.log" | grep -q 'stock-styled' && grep -q 'Violation.java' "$WORK/preflight.log" \
			&& ok "$name: preflight warns and names the file" || bad "$name: preflight did not warn on Violation.java"
	else
		grep 'WARN' "$WORK/preflight.log" | grep -q 'stock-styled' && bad "$name: preflight warned on an allowed overlay" \
			|| ok "$name: preflight stays quiet"
	fi
	rm -f "$MAIN/Violation.java"
}

violate_overlay "stock PanelComponent" '	net.runelite.client.ui.overlay.components.PanelComponent panel = new net.runelite.client.ui.overlay.components.PanelComponent();' fail
violate_overlay "white renderTextLocation" '	void draw(java.awt.Graphics2D g, net.runelite.api.Point p) { net.runelite.client.ui.overlay.OverlayUtil.renderTextLocation(g, p, "x", java.awt.Color.WHITE); }' fail
violate_overlay "PanelComponent framed by OverlayTheme" '	net.runelite.client.ui.overlay.components.PanelComponent panel = new net.runelite.client.ui.overlay.components.PanelComponent();
	void frame(java.awt.Graphics2D g) { OverlayTheme.panel(g, 10, 10); }' pass
# OverlayPanel draws the stock look by itself; bare or "framed" only by a name in a string, it fails.
violate_overlay "bare OverlayPanel" '	abstract static class Stock extends net.runelite.client.ui.overlay.OverlayPanel { }' fail
violate_overlay "OverlayPanel naming the style in a string" '	abstract static class Stock extends net.runelite.client.ui.overlay.OverlayPanel { String s = "OverlayTheme.panel"; }' fail
violate_overlay "OverlayPanel framed by OverlayTheme" '	abstract static class Framed extends net.runelite.client.ui.overlay.OverlayPanel { }
	void frame(java.awt.Graphics2D g) { OverlayTheme.panel(g, 10, 10); }' pass
# White text however it is spelled: call on another line, via a variable, new Color(255, 255, 255).
violate_overlay "white renderTextLocation on a second line" '	void draw(java.awt.Graphics2D g, net.runelite.api.Point p) {
		net.runelite.client.ui.overlay.OverlayUtil.renderTextLocation(g, p, "x",
			java.awt.Color.WHITE);
	}' fail
violate_overlay "white renderTextLocation via a variable" '	void draw(java.awt.Graphics2D g, net.runelite.api.Point p) {
		java.awt.Color c = java.awt.Color.WHITE;
		net.runelite.client.ui.overlay.OverlayUtil.renderTextLocation(g, p, "x", c);
	}' fail
violate_overlay "white renderTextLocation via new Color" '	void draw(java.awt.Graphics2D g, net.runelite.api.Point p) { net.runelite.client.ui.overlay.OverlayUtil.renderTextLocation(g, p, "x", new java.awt.Color(255, 255, 255)); }' fail
violate_overlay "coloured renderTextLocation" '	void draw(java.awt.Graphics2D g, net.runelite.api.Point p) { net.runelite.client.ui.overlay.OverlayUtil.renderTextLocation(g, p, "x", java.awt.Color.RED); }' pass

printf '\n'
if [ "$FAILURES" -gt 0 ]; then printf '%d failed\n' "$FAILURES"; exit 1; fi
printf 'template test passed\n'
