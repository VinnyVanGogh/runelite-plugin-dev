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

# The share lives under /Users/Shared, which any local user can write to.
# Refuse a folder that is a symlink, isn't ours, or that others can write,
# so nobody can plant links that redirect where we copy.
safe_dir() {
	local d=$1 owner perm
	[ -L "$d" ] && { echo "REFUSED: $d is a symlink" >&2; return 1; }
	owner=$(stat -f '%u' "$d") perm=$(stat -f '%Lp' "$d")
	[ "$owner" = "$(id -u)" ] || { echo "REFUSED: $d is not owned by you" >&2; return 1; }
	case "$perm" in *[2367]? | *[2367]) echo "REFUSED: $d is writable by others ($perm)" >&2; return 1 ;; esac
	return 0
}
parent=$(dirname "$DEST")
[ -d "$parent" ] && { safe_dir "$parent" || exit 1; }
mkdir -p "$DEST"
safe_dir "$DEST" || exit 1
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
sums=$(mktemp "$stage/sums.XXXXXX")
(cd "$DEST" && shasum -a 256 -- *.jar > "$sums")
# mktemp creates 0600; the share's readers (Windows guest login, the VM) are other users.
chmod 644 "$sums" "$DEST"/*.jar
mv -f "$sums" "$DEST/SHA256SUMS.txt"
echo "Published $found jar(s) to $DEST"
cat "$DEST/SHA256SUMS.txt"

# The UTM "RuneLite TV" VM shares ~/Shared/RuneLite (picked by mistake in
# UTM's file dialog). Mirror the whole share there too so the VM gets updates.
MIRROR="${RL_SHARE_MIRROR:-$HOME/Shared/RuneLite}"
SHARE_ROOT=$(dirname "$DEST")
if [ -d "$MIRROR" ] && [ ! -L "$MIRROR" ] && [ "$MIRROR" != "$SHARE_ROOT" ]; then
	rsync -a --delete --exclude '.publish.*' "$SHARE_ROOT/" "$MIRROR/"
	chmod -R a+rX "$MIRROR"
	echo "Mirrored to $MIRROR (VM share)"
fi
