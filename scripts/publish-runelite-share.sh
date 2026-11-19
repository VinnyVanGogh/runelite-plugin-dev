#!/usr/bin/env bash
# Publish the freshest plugin jars from ~/.runelite/sideloaded-plugins to the
# folder the Windows PC reads over SMB (/Users/Shared/RuneLite/plugins), with a
# SHA256SUMS.txt manifest. Only our plugin jars are copied; each lands as
# <slug>.jar whether the source is <slug>.jar or dev-loader--<slug>.jar
# (the newer one wins). GIM Utilities is not a jar: it runs as the client.
#
#   publish-runelite-share.sh             publish
#   publish-runelite-share.sh --dry-run   show what would be copied
#
# Build fresh jars first, e.g.:
#   ~/Documents/dev/runelite-plugin-dev/scripts/dev-loader.sh --all --install-only
set -euo pipefail

SRC="${RL_SIDELOAD_DIR:-$HOME/.runelite/sideloaded-plugins}"
DEST="${RL_SHARE_DIR:-/Users/Shared/RuneLite/plugins}"
SLUGS=(combat-vitals questpath bank-views return-sets player-compare build-guard)
DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1

[ -d "$SRC" ] || { echo "no $SRC" >&2; exit 1; }
mkdir -p "$DEST"
stage=$(mktemp -d "$DEST/.publish.XXXXXX")
trap 'rm -rf "$stage"' EXIT

found=0
for slug in "${SLUGS[@]}"; do
	best=""
	for f in "$SRC/$slug.jar" "$SRC/dev-loader--$slug.jar"; do
		[ -f "$f" ] || continue
		if [ -z "$best" ] || [ "$f" -nt "$best" ]; then best=$f; fi
	done
	if [ -z "$best" ]; then
		echo "WARNING: no jar for $slug in $SRC; the share keeps its old copy if any" >&2
		continue
	fi
	echo "$slug.jar <- $(basename "$best") ($(date -r "$best" '+%Y-%m-%d %H:%M'))"
	[ "$DRY" = 1 ] || cp -p "$best" "$stage/$slug.jar"
	found=$((found + 1))
done
[ "$found" -gt 0 ] || { echo "nothing to publish" >&2; exit 1; }
[ "$DRY" = 1 ] && exit 0

# Remove the manifest first so a reader never trusts it mid-update, move the
# jars in (same filesystem, so each mv is atomic), then write the new manifest.
rm -f "$DEST/SHA256SUMS.txt"
for f in "$stage"/*.jar; do mv -f "$f" "$DEST/"; done
(cd "$DEST" && shasum -a 256 -- *.jar > SHA256SUMS.txt.tmp && mv -f SHA256SUMS.txt.tmp SHA256SUMS.txt)
echo "Published $found jar(s) to $DEST"
cat "$DEST/SHA256SUMS.txt"
