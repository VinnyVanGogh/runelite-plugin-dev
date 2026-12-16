#!/usr/bin/env bash
#
# Build "RuneLite Dev.app": a plain macOS bundle you double-click to run the
# dev loader (scripts/dev-loader.sh --all --fast --no-prompt) with no terminal.
# It exists so tools that can only be granted a real .app (Gemini Computer Use)
# can drive the dev client.
#
#   scripts/build-dev-app.sh                  build ~/Applications/RuneLite Dev.app
#   scripts/build-dev-app.sh --out DIR        put it in DIR instead of ~/Applications
#   scripts/build-dev-app.sh --repo DIR       the checkout whose scripts/dev-loader.sh it runs
#                                             (default: this repo's main checkout)
#   scripts/build-dev-app.sh --icon FILE.png  icon source (default: icons/*.png of the main checkout)
#
# No Xcode, no jpackage, no signing: Info.plist, one shell executable and an
# icon.icns made with sips + iconutil. Rebuild it after moving the repo.
# The executable it writes is the "launcher" heredoc below.

set -uo pipefail

APP_NAME="RuneLite Dev"
APP_ID="com.vinnyvangogh.runelite-dev"
EXE_NAME="runelite-dev"

die() { printf 'build-dev-app: %s\n' "$*" >&2; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${DEV_APP_OUT_DIR:-$HOME/Applications}"
REPO=""
ICON_SRC=""

while [ $# -gt 0 ]; do
	case "$1" in
	--out) [ $# -ge 2 ] || die "--out needs a directory"; OUT_DIR=$2; shift ;;
	--repo) [ $# -ge 2 ] || die "--repo needs a directory"; REPO=$2; shift ;;
	--icon) [ $# -ge 2 ] || die "--icon needs a png"; ICON_SRC=$2; shift ;;
	-h | --help) sed -n '3,17s/^# \{0,1\}//p' "$0"; exit 0 ;;
	*) die "unknown option: $1" ;;
	esac
	shift
done

# A worktree's own path disappears when the task ends, so default to the main
# checkout: git's common dir is <main>/.git for the main checkout and every worktree.
main_checkout() {
	local common
	common=$(git -C "$SCRIPT_DIR" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 1
	dirname "$common"
}
[ -n "$REPO" ] || REPO=$(main_checkout) || die "not in a git checkout; pass --repo DIR"
REPO=$(cd "$REPO" 2>/dev/null && pwd) || die "--repo is not a directory"
[ -f "$REPO/scripts/dev-loader.sh" ] || die "$REPO/scripts/dev-loader.sh not found"

if [ -z "$ICON_SRC" ]; then
	for f in "$REPO/icons/runelite-dev.png" "$REPO"/icons/*.png; do
		[ -f "$f" ] && { ICON_SRC=$f; break; }
	done
fi
[ -n "$ICON_SRC" ] && [ -f "$ICON_SRC" ] || die "no icon: pass --icon FILE.png"

APP="$OUT_DIR/$APP_NAME.app"
mkdir -p "$OUT_DIR" || die "cannot create $OUT_DIR"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/build-dev-app.XXXXXX") || die "no temp dir"
trap 'rm -rf "$WORK"' EXIT

# ---- icon.icns: square the source, then every size iconutil wants.
ICONSET="$WORK/icon.iconset"
mkdir -p "$ICONSET"
w=$(sips -g pixelWidth "$ICON_SRC" | awk '/pixelWidth/ {print $2}')
h=$(sips -g pixelHeight "$ICON_SRC" | awk '/pixelHeight/ {print $2}')
[ -n "$w" ] && [ -n "$h" ] || die "$ICON_SRC is not an image sips can read"
side=$((w > h ? w : h))
sips -p "$side" "$side" "$ICON_SRC" --out "$WORK/square.png" >/dev/null || die "sips could not pad the icon"
for s in 16 32 128 256 512; do
	sips -z "$s" "$s" "$WORK/square.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null || die "sips resize $s failed"
	sips -z $((s * 2)) $((s * 2)) "$WORK/square.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null || die "sips resize $((s * 2)) failed"
done
iconutil -c icns "$ICONSET" -o "$WORK/icon.icns" || die "iconutil failed"

# ---- bundle: built beside the final path, then swapped in.
NEW="$WORK/$APP_NAME.app"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
cp "$WORK/icon.icns" "$NEW/Contents/Resources/icon.icns"
# The loading window (scripts/ProgressWindow.java) is Java: it cannot read .icns, so the
# bundle carries a small PNG of the same icon beside it.
cp "$ICONSET/icon_128x128@2x.png" "$NEW/Contents/Resources/icon.png" || die "could not copy the window icon"

cat > "$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key>
	<string>$APP_NAME</string>
	<key>CFBundleDisplayName</key>
	<string>$APP_NAME</string>
	<key>CFBundleIdentifier</key>
	<string>$APP_ID</string>
	<key>CFBundleExecutable</key>
	<string>$EXE_NAME</string>
	<key>CFBundleIconFile</key>
	<string>icon</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSMinimumSystemVersion</key>
	<string>11.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST
plutil -lint "$NEW/Contents/Info.plist" >/dev/null || die "generated Info.plist is not valid"

EXE="$NEW/Contents/MacOS/$EXE_NAME"
RUN_SH="$NEW/Contents/Resources/run.sh"
{
	printf '#!/bin/bash\n'
	printf '# Written by scripts/build-dev-app.sh. Do not edit; rebuild instead.\n'
	printf 'DEV_APP_REPO=${DEV_APP_REPO:-%q}\n' "$REPO"
	printf 'DEV_APP_NAME=%q\n' "$APP_NAME"
	cat <<'LAUNCHER'
# Double-click entry: run the dev loader headless and log everything, or, if a
# loader session is already live, bring its client to the front instead.
set -u
# Finder starts apps with a bare PATH; the loader needs git, gh, java.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"
if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then
	JAVA_HOME=$(/usr/libexec/java_home 2>/dev/null) && export JAVA_HOME
fi
STATE_DIR="$HOME/.runelite/dev-loader"
LOG="$STATE_DIR/app.log"
LOCK="$STATE_DIR/pid"
mkdir -p "$STATE_DIR"
exec </dev/null >>"$LOG" 2>&1
export DEV_LOADER_APP_LOG="${DEV_LOADER_APP_LOG:-$LOG}"
printf '\n=== %s: RuneLite Dev.app launched ===\n' "$(date '+%Y-%m-%d %H:%M:%S')"

activate() { # activate <pid...>: bring those processes' windows to the front
	if [ -n "${DEV_APP_ACTIVATE:-}" ]; then
		"$DEV_APP_ACTIVATE" "$@"
		return
	fi
	local p
	for p in "$@"; do
		osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $p) to true" ||
			echo "could not activate pid $p"
	done
}

pid=$(cat "$LOCK" 2>/dev/null || true)
if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
	echo "dev-loader (pid $pid) is already running; bringing its client to the front."
	# The loader's descendants: gradle, then the client JVM.
	pids=$(pgrep -f 'net\.runelite\.client\.RuneLite|PluginTest --developer-mode' 2>/dev/null || true)
	# shellcheck disable=SC2086 # one word per pid
	activate "$pid" $pids # with the native launcher, $pid is the client's process
	exit 0
fi

ICON="$(cd "$(dirname "$0")/../Resources" 2>/dev/null && pwd)/icon.icns"
LOADER=(bash "$DEV_APP_REPO/scripts/dev-loader.sh" --all --fast --no-prompt --dock-name "$DEV_APP_NAME" --dock-icon "$ICON")
if [ -n "${DEV_APP_PRINT_EXEC:-}" ]; then
	# Native launcher (Contents/MacOS): the loader writes the java command to
	# this file and the launcher starts the JVM in the app's own process, so
	# the client window belongs to the app (Gemini computer use can find it).
	exec "${LOADER[@]}" --print-exec "$DEV_APP_PRINT_EXEC"
fi
# No native launcher: the loader ends by `exec java ...`, so this process
# becomes the client JVM (macOS then sees it as "java", not as this app).
exec "${LOADER[@]}" --exec
LAUNCHER
} > "$RUN_SH"
bash -n "$RUN_SH" || die "generated run.sh has a syntax error"

# The app's executable: the native launcher (scripts/dev-app/launcher.c) when
# clang is here, else run.sh itself.
if command -v clang >/dev/null 2>&1 &&
	clang -O2 -Wall -framework CoreFoundation -framework CoreGraphics \
		-o "$EXE" "$SCRIPT_DIR/dev-app/launcher.c" 2>"$WORK/clang.log"; then
	codesign --force -s - "$NEW" >/dev/null 2>&1 || printf 'build-dev-app: warning: ad-hoc codesign failed\n' >&2
	LAUNCHER_KIND="native launcher (JVM runs in the app's process)"
else
	[ -s "$WORK/clang.log" ] && cat "$WORK/clang.log" >&2
	printf 'build-dev-app: warning: clang unavailable or failed; the client window will belong to "java", not the app\n' >&2
	cp "$RUN_SH" "$EXE" || die "could not write $EXE"
	LAUNCHER_KIND="bash launcher (exec java)"
fi
chmod 755 "$EXE" "$RUN_SH" || die "chmod failed"

rm -rf "$APP"
mv "$NEW" "$APP" || die "could not place $APP"
printf 'Built %s\n  runs:  %s/scripts/dev-loader.sh --all --fast --no-prompt\n  via:   %s\n  log:   ~/.runelite/dev-loader/app.log\n' "$APP" "$REPO" "$LAUNCHER_KIND"
