#!/usr/bin/env bash
#
# Vendor the shared overlay/panel kit (template/kit/) into a plugin, and check
# that a plugin's vendored copy is current.
#
# Plugin Hub plugins cannot share a runtime library, so the kit is copied into
# each plugin as source, under <plugin package>.kit, with a version marker:
#   - KitVersion.VERSION in the vendored sources
#   - .rl-kit in the plugin root: the version plus a sha256 of every vendored file
#
#   scripts/kit-sync.sh <plugin-dir>                 copy/refresh the kit
#   scripts/kit-sync.sh --check <plugin-dir>         exit 1 if stale, modified or missing
#   scripts/kit-sync.sh --check-all [root]           sweep every plugin under root
#                                                    (default ~/Documents/dev/runelite_plugins)
#
# Check verdicts: CURRENT, STALE (older kit version), MODIFIED (hand-edited
# copy of the current version), MISSING (a kit file is gone), NOT ADOPTED
# (no .rl-kit; informational in --check-all, failing with --strict).
# Edit the kit in template/kit/, never in a plugin's copy.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT="${KIT_SRC:-$HERE/../template/kit}"
VERSION="$(tr -d '[:space:]' < "$KIT/VERSION")"

die() { printf 'kit-sync: %s\n' "$*" >&2; exit 2; }

usage() { sed -n '3,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2; }

# Prints the package of the plugin's @PluginDescriptor class.
plugin_package() {
	local dir="$1" file
	file="$(grep -rl --include='*.java' '@PluginDescriptor' "$dir/src/main/java" 2>/dev/null | head -1 || true)"
	[ -n "$file" ] || die "$dir: no @PluginDescriptor class under src/main/java"
	sed -n 's/^package \(.*\);/\1/p' "$file" | head -1
}

# render <template-file> <package>: substitute the placeholders.
render() {
	LC_ALL=C sed -e "s|__PACKAGE__|$2|g" -e "s|__KIT_VERSION__|$VERSION|g" "$1"
}

# Prints "<kind> <template-file> <plugin-relative-path>" for every vendored file.
kit_files() {
	local pkgpath="$1" f
	for f in "$KIT"/src/*.java; do
		[ -e "$f" ] || continue
		printf 'main %s src/main/java/%s/kit/%s\n' "$f" "$pkgpath" "$(basename "$f")"
	done
	for f in "$KIT"/test/*.java; do
		[ -e "$f" ] || continue
		printf 'test %s src/test/java/%s/kit/%s\n' "$f" "$pkgpath" "$(basename "$f")"
	done
}

sha() { shasum -a 256 | cut -d' ' -f1; }

sync_one() {
	local dir="$1" pkg pkgpath manifest kind src rel
	pkg="$(plugin_package "$dir")"
	pkgpath="$(printf '%s' "$pkg" | tr . /)"
	manifest="$dir/.rl-kit"
	printf 'kit-version %s\n' "$VERSION" > "$manifest.tmp"
	while read -r kind src rel; do
		mkdir -p "$(dirname "$dir/$rel")"
		render "$src" "$pkg" > "$dir/$rel"
		printf '%s  %s\n' "$(sha < "$dir/$rel")" "$rel" >> "$manifest.tmp"
	done < <(kit_files "$pkgpath")
	mv "$manifest.tmp" "$manifest"
	printf 'kit-sync: %s now at kit %s (%s.kit)\n' "$dir" "$VERSION" "$pkg"
}

# check_one <dir> -> prints a verdict, returns 0 when current.
check_one() {
	local dir="$1" pkg pkgpath have kind src rel expected problems=0 verdict
	if [ ! -f "$dir/.rl-kit" ]; then
		printf 'NOT ADOPTED  %s\n' "$dir"
		return 3
	fi
	pkg="$(plugin_package "$dir")"
	pkgpath="$(printf '%s' "$pkg" | tr . /)"
	have="$(sed -n 's/^kit-version //p' "$dir/.rl-kit")"
	while read -r kind src rel; do
		expected="$(render "$src" "$pkg" | sha)"
		if [ ! -f "$dir/$rel" ]; then
			printf '  missing   %s\n' "$rel"; problems=1
		elif [ "$(sha < "$dir/$rel")" != "$expected" ]; then
			printf '  differs   %s\n' "$rel"; problems=1
		fi
	done < <(kit_files "$pkgpath")
	if [ "$have" != "$VERSION" ]; then
		verdict="STALE       $dir (kit $have, current $VERSION): run scripts/kit-sync.sh $dir"
		problems=1
	elif [ "$problems" -eq 1 ]; then
		verdict="MODIFIED    $dir (kit $VERSION, vendored files differ from the template): re-run scripts/kit-sync.sh, never hand-edit"
	else
		verdict="CURRENT     $dir (kit $VERSION)"
	fi
	printf '%s\n' "$verdict"
	return "$problems"
}

check_all() {
	local root="$1" strict="$2" status=0 dir rc
	[ -d "$root" ] || die "no such directory: $root"
	while IFS= read -r dir; do
		[ -d "$dir/src/main/java" ] || continue
		rc=0
		check_one "$dir" || rc=$?
		case "$rc" in
			0) ;;
			3) [ "$strict" = 1 ] && status=1 ;;
			*) status=1 ;;
		esac
	done < <(find "$root" -maxdepth 3 -name build.gradle -not -path '*/node_modules/*' -exec dirname {} \; | sort)
	return "$status"
}

MODE=sync; STRICT=0; TARGET=""
while [ $# -gt 0 ]; do
	case "$1" in
		--check)     MODE=check; shift ;;
		--check-all) MODE=all; shift ;;
		--strict)    STRICT=1; shift ;;
		-h|--help)   usage ;;
		*)           TARGET="$1"; shift ;;
	esac
done

case "$MODE" in
	sync)
		[ -n "$TARGET" ] || usage
		[ -d "$TARGET" ] || die "no such directory: $TARGET"
		sync_one "$TARGET" ;;
	check)
		[ -n "$TARGET" ] || usage
		rc=0; check_one "$TARGET" || rc=$?
		[ "$rc" -eq 3 ] && { [ "$STRICT" = 1 ] && exit 1 || exit 0; }
		exit "$rc" ;;
	all)
		check_all "${TARGET:-$HOME/Documents/dev/runelite_plugins}" "$STRICT" ;;
esac
