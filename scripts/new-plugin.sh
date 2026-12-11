#!/usr/bin/env bash
#
# Scaffolds a RuneLite Plugin Hub plugin from the template.
#
#   new-plugin.sh "Combat Vitals" [options]
#
# Options:
#   --dir DIR            where to create it
#                        (default ~/Documents/dev/runelite_plugins/<slug>-plugin)
#   --author NAME        author for the manifest and licence (default: git user.name)
#   --description TEXT   one-line description for the manifest
#   --tags a,b,c         Plugin Hub search tags
#   --package PKG        java package (default com.<author-slug>.<slug-nodash>)
#   --with a,b,c         modules: overlay, http, pure-logic, inventory, stats, storage, report-bug, panel
#   --runelite VERSION   pin a runelite-client version (default: latest published)
#   --no-git             skip git init and the first commit
#
# Everything it writes is either from template/core (always) or
# template/modules/<name> (opted in). Nothing is invented at runtime.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$HERE")"
TEMPLATE="$ROOT/template"

die() { printf 'error: %s\n' "$1" >&2; exit 1; }
say() { printf '  %s\n' "$1"; }

# ---------------------------------------------------------------- arguments

DISPLAY_NAME="${1:-}"
[ -n "$DISPLAY_NAME" ] || die "usage: new-plugin.sh \"Display Name\" [options]"
shift

TARGET_DIR=""
AUTHOR="$(git config --global user.name 2>/dev/null || echo "")"
DESCRIPTION=""
TAGS=""
PACKAGE=""
MODULES=""
RUNELITE_VERSION=""
DO_GIT=1

while [ $# -gt 0 ]; do
	case "$1" in
		--dir)         TARGET_DIR="$2"; shift 2 ;;
		--author)      AUTHOR="$2"; shift 2 ;;
		--description) DESCRIPTION="$2"; shift 2 ;;
		--tags)        TAGS="$2"; shift 2 ;;
		--package)     PACKAGE="$2"; shift 2 ;;
		--with)        MODULES="$2"; shift 2 ;;
		--runelite)    RUNELITE_VERSION="$2"; shift 2 ;;
		--no-git)      DO_GIT=0; shift ;;
		*)             die "unknown option: $1" ;;
	esac
done

[ -n "$AUTHOR" ] || die "no author: pass --author, or set git config --global user.name"

# ------------------------------------------------------------- derived names

# POSIX sed only: BSD sed has no \+, so the repeat is spelled out.
slugify() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' \
	| sed -e 's/[^a-z0-9][^a-z0-9]*/-/g' -e 's/^-//' -e 's/-$//'; }

SLUG="$(slugify "$DISPLAY_NAME")"
AUTHOR_SLUG="$(slugify "$AUTHOR" | tr -d '-')"
CLASS_PREFIX="$(printf '%s' "$DISPLAY_NAME" | sed 's/[^A-Za-z0-9 ]//g' | awk '{for(i=1;i<=NF;i++){printf "%s%s", toupper(substr($i,1,1)), substr($i,2)}}')"
PKG_LEAF="$(printf '%s' "$SLUG" | tr -d '-')"
[ -n "$PACKAGE" ] || PACKAGE="com.${AUTHOR_SLUG}.${PKG_LEAF}"
PKGPATH="$(printf '%s' "$PACKAGE" | tr '.' '/')"

# The config group is frozen from the first published version onward: renaming
# it silently resets every user's settings. AGENTS.md also requires it to be
# specific rather than generic, so it is the full slug, not a shortened one.
CONFIG_GROUP="$SLUG"

[ -n "$DESCRIPTION" ] || DESCRIPTION="$DISPLAY_NAME for Old School RuneScape"
[ -n "$TAGS" ] || TAGS="$(printf '%s' "$SLUG" | tr '-' ',')"
# Every plugin lives under one directory, each its own git repo, so the dev
# directory does not fill up with repos that cannot be told apart from
# everything else in it.
PLUGIN_ROOT="${RUNELITE_PLUGIN_ROOT:-$HOME/Documents/dev/runelite_plugins}"
[ -n "$TARGET_DIR" ] || TARGET_DIR="$PLUGIN_ROOT/${SLUG}-plugin"
mkdir -p "$(dirname "$TARGET_DIR")"

[ -e "$TARGET_DIR" ] && die "$TARGET_DIR already exists"

# ------------------------------------------------------- is the slug taken?

# The slug is the config group is the plugin's identity on the Hub, and the
# config group freezes at the first published version. A collision found at
# review is a rename after that point, so it is checked here rather than
# documented somewhere hopeful.
#
# The Hub's index is the authority: it maps every live plugin slug to its
# install count.
say "checking the Hub for a plugin already called \"$SLUG\"..."
HUB_VERSION="$(curl -fsS --max-time 10 \
	https://raw.githubusercontent.com/runelite/plugin-hub/master/runelite.version 2>/dev/null || true)"
if [ -n "$HUB_VERSION" ]; then
	TAKEN="$(curl -fsS --max-time 15 \
		"https://api.runelite.net/runelite-${HUB_VERSION}/pluginhub" 2>/dev/null \
		| tr ',' '\n' | grep -c "\"${SLUG}\":" || true)"
	if [ "${TAKEN:-0}" -gt 0 ]; then
		INSTALLS="$(curl -fsS --max-time 15 \
			"https://api.runelite.net/runelite-${HUB_VERSION}/pluginhub" 2>/dev/null \
			| tr ',' '\n' | sed -n "s/.*\"${SLUG}\": *\([0-9]*\).*/\1/p" | head -1)"
		die "the slug \"$SLUG\" is already on the Plugin Hub (${INSTALLS:-?} installs).
       Pick a different display name, or pass --package and rename by hand.
       Check it yourself:
         curl -s https://api.runelite.net/runelite-${HUB_VERSION}/pluginhub | grep '\"$SLUG\"'"
	fi
	say "\"$SLUG\" is free"
else
	say "could not reach the Hub index; the slug was NOT checked"
	say "verify it before submitting: the config group freezes on first publish"
fi

# Java identifiers cannot start with a digit or contain a dash.
case "$CLASS_PREFIX" in
	""|[0-9]*) die "cannot derive a Java class name from \"$DISPLAY_NAME\"" ;;
esac

# --------------------------------------------------------- runelite version

if [ -z "$RUNELITE_VERSION" ]; then
	say "resolving the latest runelite-client version..."
	# <release>, not <latest>: <latest> is whatever was published last and is
	# routinely a -SNAPSHOT, which must never be pinned in a submitted build.
	RUNELITE_VERSION="$(curl -fsS --max-time 15 \
		https://repo.runelite.net/net/runelite/client/maven-metadata.xml 2>/dev/null \
		| sed -n 's:.*<release>\(.*\)</release>.*:\1:p' | head -1 || true)"
	case "$RUNELITE_VERSION" in
		*-SNAPSHOT) say "refusing the snapshot $RUNELITE_VERSION"; RUNELITE_VERSION="" ;;
	esac
fi
if [ -z "$RUNELITE_VERSION" ]; then
	# 1.13.x or newer: the template's @PluginDescriptor(internalName) and the
	# storage module's Filepath API do not exist in 1.12.x.
	RUNELITE_VERSION="1.13.6"
	say "could not reach repo.runelite.net; pinning the known-good $RUNELITE_VERSION"
	say "check https://repo.runelite.net/net/runelite/client/maven-metadata.xml and bump it"
fi

# ------------------------------------------------------------------ preview

TAGS_ARRAY="$(printf '%s' "$TAGS" | awk -F, '{for(i=1;i<=NF;i++){printf "%s\"%s\"", (i>1?", ":""), $i}}')"

cat <<PREVIEW

Scaffolding a RuneLite plugin:

  display name    $DISPLAY_NAME
  directory       $TARGET_DIR
  slug            $SLUG
  package         $PACKAGE
  main class      ${CLASS_PREFIX}Plugin
  config group    $CONFIG_GROUP        <- frozen once published
  runelite        $RUNELITE_VERSION
  modules         ${MODULES:-(none)}

PREVIEW

# ------------------------------------------------------------------- render

substitute() {
	# Order matters: __CLASS_PREFIX__ must be replaced before __PACKAGE__ would
	# match inside it, and __PKGPATH__ before __PACKAGE__ for the same reason.
	LC_ALL=C sed \
		-e "s|__PKGPATH__|${PKGPATH}|g" \
		-e "s|__CLASS_PREFIX__|${CLASS_PREFIX}|g" \
		-e "s|__PACKAGE__|${PACKAGE}|g" \
		-e "s|__DISPLAY_NAME__|${DISPLAY_NAME}|g" \
		-e "s|__DESCRIPTION__|${DESCRIPTION}|g" \
		-e "s|__CONFIG_GROUP__|${CONFIG_GROUP}|g" \
		-e "s|__SLUG__|${SLUG}|g" \
		-e "s|__AUTHOR__|${AUTHOR}|g" \
		-e "s|__YEAR__|$(date +%Y)|g" \
		-e "s|__TAGS_ARRAY__|${TAGS_ARRAY}|g" \
		-e "s|__TAGS__|${TAGS}|g" \
		-e "s|__RUNELITE_VERSION__|${RUNELITE_VERSION}|g"
}

mkdir -p "$TARGET_DIR"
say "copying core..."

# Binaries and the wrapper are copied byte for byte; everything else is
# rendered. Running sed over gradle-wrapper.jar would corrupt it.
(cd "$TEMPLATE/core" && find . -type f) | while read -r rel; do
	rel="${rel#./}"
	dest="$TARGET_DIR/$(printf '%s' "$rel" | sed "s|__PKGPATH__|${PKGPATH}|; s|__CLASS_PREFIX__|${CLASS_PREFIX}|")"
	mkdir -p "$(dirname "$dest")"
	case "$rel" in
		*.jar|*.png|*.jpg|gradlew|gradlew.bat)
			cp "$TEMPLATE/core/$rel" "$dest" ;;
		*)
			substitute < "$TEMPLATE/core/$rel" > "$dest" ;;
	esac
done
chmod +x "$TARGET_DIR/gradlew"

MAIN_SRC="$TARGET_DIR/src/main/java/$PKGPATH"
TEST_SRC="$TARGET_DIR/src/test/java/$PKGPATH"

# ------------------------------------------------------------------ modules

# Each fragment is spliced at its marker in the plugin (or config) class, so a
# module contributes its own fields, registration and teardown without any
# hand-editing afterwards.
splice() {
	local marker="$1" fragment="$2" file="$3" gap="${4:-2}"
	[ -s "$fragment" ] || return 0
	python3 - "$marker" "$fragment" "$file" "$gap" <<'PY'
import sys
marker, fragment, target, gap = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
body = open(fragment).read().rstrip("\n")
src = open(target).read()
if marker not in src:
    sys.exit(f"marker {marker} missing from {target}")
# Insert above the marker so the marker survives for the next module.
out = []
for line in src.splitlines(keepends=True):
    if marker in line:
        out.append(body + ("\n" * gap))
    out.append(line)
open(target, "w").write("".join(out))
PY
}

PLUGIN_FILE="$MAIN_SRC/${CLASS_PREFIX}Plugin.java"
CONFIG_FILE="$MAIN_SRC/${CLASS_PREFIX}Config.java"

if [ -n "$MODULES" ]; then
	IFS=',' read -r -a MODULE_LIST <<< "$MODULES"
	for module in "${MODULE_LIST[@]}"; do
		module="$(printf '%s' "$module" | tr -d ' ')"
		[ -n "$module" ] || continue
		src="$TEMPLATE/modules/$module"
		[ -d "$src" ] || die "no such module: $module (see $TEMPLATE/modules/BACKLOG.md)"
		say "adding module: $module"

		for f in "$src"/src/*.java; do
			[ -e "$f" ] || continue
			name="$(basename "$f" | sed "s|__CLASS_PREFIX__|${CLASS_PREFIX}|")"
			substitute < "$f" > "$MAIN_SRC/$name"
		done
		for f in "$src"/test/*.java; do
			[ -e "$f" ] || continue
			name="$(basename "$f" | sed "s|__CLASS_PREFIX__|${CLASS_PREFIX}|")"
			substitute < "$f" > "$TEST_SRC/$name"
		done

		tmp="$(mktemp -d "${TMPDIR:-/tmp}/rl-mod.XXXXXX")"
		for part in imports fields startup shutdown methods config config_imports; do
			[ -e "$src/inject/$part.java" ] || continue
			substitute < "$src/inject/$part.java" > "$tmp/$part.java"
		done
		splice "__INJECT_IMPORTS__"        "$tmp/imports.java"        "$PLUGIN_FILE"
		splice "__INJECT_FIELDS__"         "$tmp/fields.java"         "$PLUGIN_FILE"
		splice "__INJECT_STARTUP__"        "$tmp/startup.java"        "$PLUGIN_FILE"
		splice "__INJECT_SHUTDOWN__"       "$tmp/shutdown.java"       "$PLUGIN_FILE"
		splice "__INJECT_METHODS__"        "$tmp/methods.java"        "$PLUGIN_FILE"
		splice "__INJECT_CONFIG_IMPORTS__" "$tmp/config_imports.java" "$CONFIG_FILE"
		splice "__INJECT_CONFIG_ITEMS__"   "$tmp/config.java"         "$CONFIG_FILE"
		if [ -e "$src/inject/readme_settings.md" ]; then
			substitute < "$src/inject/readme_settings.md" > "$tmp/readme_settings.md"
			splice "<!-- __INJECT_README_SETTINGS__ -->" "$tmp/readme_settings.md" "$TARGET_DIR/README.md" 1
		fi
		rm -rf "$tmp"
	done
fi

# The markers have done their job. Leaving them would ship commented-out
# placeholders in a repo a reviewer reads. Removing them leaves the blank lines
# that sat around them, so the runs get collapsed just below.
LC_ALL=C sed -i '' \
	-e '/__INJECT_IMPORTS__/d' -e '/__INJECT_FIELDS__/d' \
	-e '/__INJECT_STARTUP__/d' -e '/__INJECT_SHUTDOWN__/d' \
	-e '/__INJECT_METHODS__/d' -e '/__INJECT_CONFIG_IMPORTS__/d' \
	-e '/__INJECT_CONFIG_ITEMS__/d' -e '/__INJECT_README_SETTINGS__/d' \
	"$PLUGIN_FILE" "$CONFIG_FILE" "$TARGET_DIR/README.md" 2>/dev/null || \
LC_ALL=C sed -i \
	-e '/__INJECT_IMPORTS__/d' -e '/__INJECT_FIELDS__/d' \
	-e '/__INJECT_STARTUP__/d' -e '/__INJECT_SHUTDOWN__/d' \
	-e '/__INJECT_METHODS__/d' -e '/__INJECT_CONFIG_IMPORTS__/d' \
	-e '/__INJECT_CONFIG_ITEMS__/d' -e '/__INJECT_README_SETTINGS__/d' \
	"$PLUGIN_FILE" "$CONFIG_FILE" "$TARGET_DIR/README.md"

# Splicing several fragments at one marker leaves runs of blank lines where
# the marker used to be, and two modules can inject the same import. Collapse
# blank lines and drop duplicate import lines so the generated file reads clean.
python3 -c '
import re, sys
for path in sys.argv[1:]:
    seen = set()
    lines = []
    for line in open(path).read().splitlines(keepends=True):
        stripped = line.strip()
        if stripped.startswith("import ") and stripped.endswith(";"):
            if stripped in seen:
                continue
            seen.add(stripped)
        lines.append(line)
    src = "".join(lines)
    open(path, "w").write(re.sub(r"\n{3,}", "\n\n", src))
' "$PLUGIN_FILE" "$CONFIG_FILE"

# ------------------------------------------------------------------ scripts

say "vendoring the hub scripts..."
mkdir -p "$TARGET_DIR/scripts"
cp "$HERE/preflight.sh" "$HERE/hub-watch.py" "$HERE/install-watcher.sh" "$HERE/pr-dash.py" "$TARGET_DIR/scripts/"
chmod +x "$TARGET_DIR/scripts/preflight.sh" "$TARGET_DIR/scripts/hub-watch.py" \
	"$TARGET_DIR/scripts/install-watcher.sh" "$TARGET_DIR/scripts/pr-dash.py"

# --------------------------------------------------------------------- perf

# Every plugin gets the shared performance kit: budgets are part of done.
# Same script a retrofit uses, so the two cannot drift.
bash "$HERE/add-perf.sh" "$TARGET_DIR" --slug "$SLUG" --name "$DISPLAY_NAME"

# -------------------------------------------------------------------- icon

# A 1x1 transparent PNG, so the repo has a real PNG at the expected path from
# the start. Replace it before submitting: this one is a placeholder, and
# AGENTS.md is explicit that the file must genuinely be a PNG.
printf '\211PNG\r\n\032\n' > "$TARGET_DIR/icon.png"
printf '\0\0\0\015IHDR\0\0\0\001\0\0\0\001\010\006\0\0\0\037\025\304\211' >> "$TARGET_DIR/icon.png"
printf '\0\0\0\012IDATx\234c\140\0\0\0\002\0\001\343\265\247\304' >> "$TARGET_DIR/icon.png"
printf '\0\0\0\0IEND\256B\140\202' >> "$TARGET_DIR/icon.png"

# ---------------------------------------------------------------------- git

if [ "$DO_GIT" -eq 1 ]; then
	say "initialising git..."
	git -C "$TARGET_DIR" init -q
	git -C "$TARGET_DIR" add -A
	git -C "$TARGET_DIR" -c commit.gpgsign=false commit -q -m "chore: scaffold ${DISPLAY_NAME}" || \
		say "first commit failed; the files are staged"
fi

cat <<DONE

Done: $TARGET_DIR

Next, in order:

  1. Fill in BRIEF.md Phase 0 before writing any feature code.
     Every feature needs a rule it lands near and a precedent that shows it is
     allowed. The runelite-compliance skill is the checklist.

  2. ./gradlew build          compiles and runs the tests
     ./gradlew run            launches a developer client

  3. Replace icon.png. The scaffold wrote a 1x1 placeholder.

  4. scripts/preflight.sh     before you open the Plugin Hub PR

The config group is "$CONFIG_GROUP" and is frozen from the first published
version. Change it now if it is wrong; after publication it needs a migration.
DONE
