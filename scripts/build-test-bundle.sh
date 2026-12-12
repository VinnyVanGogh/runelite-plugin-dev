#!/usr/bin/env bash
# Build the Windows tester bundle: one jar per plugin, SHA256SUMS,
# BUNDLE-MANIFEST.txt and a release-pinned Run-TestBundle.cmd, staged in a
# folder ready to attach to a GitHub Release. bash 3.2 safe (macOS default).
#
#   scripts/build-test-bundle.sh <tag> [--dry-run] [--no-build] [--allow-dirty]
#                                [--plugins-root DIR] [--out DIR] [--only a,b]
#
# It never publishes anything: it prints the `gh release create` command for
# the Board to run. It never reads or writes ~/.runelite.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
TEMPLATE="$REPO_ROOT/tools/windows/Run-TestBundle.cmd"
GH_REPO="VinnyVanGogh/runelite-plugin-dev"

# slug (directory name under the plugins root). One jar per slug, named <slug>.jar.
DEFAULT_PLUGINS="quest-route-plugin group-ironman-plugin discord-relay-plugin player-compare-plugin group-shopping-plugin skill-boosts-plugin build-guard-plugin combat-vitals-plugin"

PLUGINS_ROOT="${BUNDLE_PLUGINS_ROOT:-$HOME/Documents/dev/runelite_plugins/10-plugins-owned}"
OUT_DIR=""
TAG=""
DRY_RUN=0
NO_BUILD=0
ALLOW_DIRTY=0
ONLY=""

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
	sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
	exit "${1:-0}"
}

while [ $# -gt 0 ]; do
	case "$1" in
		--dry-run) DRY_RUN=1 ;;
		--no-build) NO_BUILD=1 ;;
		--allow-dirty) ALLOW_DIRTY=1 ;;
		--plugins-root) [ $# -ge 2 ] || die "--plugins-root needs a value"; PLUGINS_ROOT=$2; shift ;;
		--out) [ $# -ge 2 ] || die "--out needs a value"; OUT_DIR=$2; shift ;;
		--only) [ $# -ge 2 ] || die "--only needs a value"; ONLY=$2; shift ;;
		-h|--help) usage 0 ;;
		-*) die "unknown option: $1" ;;
		*) [ -z "$TAG" ] || die "only one tag allowed"; TAG=$1 ;;
	esac
	shift
done

[ -n "$TAG" ] || { usage 1 >&2; }
case "$TAG" in
	*[!A-Za-z0-9._-]*|"") die "tag '$TAG' may only use letters, digits, . _ -" ;;
esac

PLUGINS="$DEFAULT_PLUGINS"
if [ -n "$ONLY" ]; then
	PLUGINS=$(printf '%s' "$ONLY" | tr ',' ' ')
fi

[ -d "$PLUGINS_ROOT" ] || die "plugins root not found: $PLUGINS_ROOT"

sha256_of() {
	if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
	else shasum -a 256 "$1" | awk '{print $1}'; fi
}

dirty_of() {
	if [ -n "$(git -C "$1" status --porcelain 2>/dev/null)" ]; then echo dirty; else echo clean; fi
}

# Check every plugin is there and is a git repo before doing anything.
for p in $PLUGINS; do
	d="$PLUGINS_ROOT/$p"
	[ -d "$d" ] || die "plugin directory missing: $d"
	git -C "$d" rev-parse --verify HEAD >/dev/null 2>&1 || die "not a git repo with a commit: $d"
done

# Refuse a jar that would break a Windows tester: shadowed RuneLite/dependency
# classes, or macOS natives. Needs unzip (ships with macOS).
check_thin_jar() {
	local p=$1 jar=$2 listing
	listing=$(unzip -Z1 "$jar" 2>/dev/null) || die "$p: cannot read $jar as a zip"
	if printf '%s\n' "$listing" | grep -q -e '^net/runelite/client/' -e '^net/runelite/api/' -e '^okhttp3/' -e '^com/google/guava/' -e '^com/google/common/' -e '^com/apple/eawt/'; then
		die "$p: $(basename "$jar") is a fat jar (bundles RuneLite or dependency classes); build the thin jar with ./gradlew jar"
	fi
	if printf '%s\n' "$listing" | grep -q -i -e '\.dylib$' -e '\.jnilib$' -e '^darwin/' -e '^macos/' -e '^osx/' -e 'mac-os' -e 'macosx'; then
		die "$p: $(basename "$jar") contains macOS natives; it will not run on Windows"
	fi
}

remote_of() {
	local url
	url=$(git -C "$1" config --get remote.origin.url 2>/dev/null || true)
	[ -n "$url" ] && printf '%s' "$url" || printf '(no origin remote)'
}

if [ "$DRY_RUN" = 1 ]; then
	printf 'Dry run: bundle %s from %s (nothing is built or written)\n' "$TAG" "$PLUGINS_ROOT"
	for p in $PLUGINS; do
		d="$PLUGINS_ROOT/$p"
		printf '  %-24s %s  %s  %s\n' "$p" "$(git -C "$d" rev-parse --short=12 HEAD)" "$(dirty_of "$d")" "$(remote_of "$d")"
	done
	exit 0
fi

# Real run: refuse a dirty tree, since the manifest's commit would be a lie.
if [ "$ALLOW_DIRTY" != 1 ]; then
	for p in $PLUGINS; do
		[ "$(dirty_of "$PLUGINS_ROOT/$p")" = clean ] || die "$p has uncommitted changes; commit them or pass --allow-dirty"
	done
fi
[ -f "$TEMPLATE" ] || die "launcher template missing: $TEMPLATE"

[ -n "$OUT_DIR" ] || OUT_DIR="$REPO_ROOT/build/test-bundle/$TAG"
[ ! -e "$OUT_DIR" ] || [ -z "$(ls -A "$OUT_DIR" 2>/dev/null)" ] || die "output folder is not empty: $OUT_DIR"
mkdir -p "$OUT_DIR"

MANIFEST="$OUT_DIR/BUNDLE-MANIFEST.txt"
{
	printf 'Test bundle %s\n' "$TAG"
	printf 'Built %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
	printf '\n'
} > "$MANIFEST"
: > "$OUT_DIR/SHA256SUMS"

for p in $PLUGINS; do
	d="$PLUGINS_ROOT/$p"
	if [ "$NO_BUILD" != 1 ]; then
		[ -f "$d/gradlew" ] || die "$p has no gradlew"
		printf 'Building %s ...\n' "$p"
		# run through sh so a lost exec bit on the wrapper does not matter
		# thin jar only: the tester's RuneLite supplies the client classes, and a
		# shadow jar bundles them (and the build host's natives) into the plugin
		(cd "$d" && sh ./gradlew --console=plain jar) >&2 || die "build failed: $p"
	fi
	# newest thin jar the build left behind (never a shadow *-all.jar)
	jar=$(ls -t "$d"/build/libs/*.jar 2>/dev/null | grep -v -e '-all\.jar$' -e '-sources\.jar$' -e '-javadoc\.jar$' | head -n 1 || true)
	[ -n "$jar" ] && [ -f "$jar" ] || die "$p: no thin build/libs/*.jar (build it, or drop --no-build)"
	check_thin_jar "$p" "$jar"
	name="$p.jar"
	cp "$jar" "$OUT_DIR/$name"
	hash=$(sha256_of "$OUT_DIR/$name")
	# two spaces: text-mode `sha256sum -c` format, which the launcher parses
	printf '%s  %s\n' "$hash" "$name" >> "$OUT_DIR/SHA256SUMS"
	printf '%s  %s  %s  %s  %s\n' "$name" "$(git -C "$d" rev-parse HEAD)" "$(dirty_of "$d")" "$(remote_of "$d")" "$(basename "$jar")" >> "$MANIFEST"
done

SUMS_HASH=$(sha256_of "$OUT_DIR/SHA256SUMS")

# Pin the launcher to this tag and to the checksum list, with Windows line
# endings (a polyglot .cmd with bare LF is fragile in cmd.exe).
awk -v tag="$TAG" -v sums="$SUMS_HASH" '{
	gsub(/@@TAG@@/, tag); gsub(/@@SUMS_SHA256@@/, sums); printf "%s\r\n", $0
}' "$TEMPLATE" > "$OUT_DIR/Run-TestBundle.cmd"

printf '\nStaged in %s\n' "$OUT_DIR"
ls -1 "$OUT_DIR"
cat <<EOF

Nothing was published. To cut the release, review the folder, then run:

  gh release create $TAG --repo $GH_REPO --prerelease \\
    --title "Test bundle $TAG" \\
    --notes-file "$MANIFEST" \\
    "$OUT_DIR"/*

Testers then double-click Run-TestBundle.cmd from that release page.
EOF
