#!/usr/bin/env bash
#
# Installs (or removes) a launchd agent that polls the Plugin Hub for this
# plugin and posts a macOS notification when it lands.
#
#   scripts/install-watcher.sh [--interval SECONDS] [--uninstall]
#
# launchd rather than cron, deliberately: cron on macOS misses fires while the
# machine is asleep and runs outside the GUI session, where a notification has
# nowhere to appear. launchd catches up a missed StartInterval on wake and runs
# in the user's session, which is the whole point of wanting a popup.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git -C "$HERE" rev-parse --show-toplevel 2>/dev/null || dirname "$HERE")"
SLUG="$(python3 -c "import json;print(json.load(open('$ROOT/.hubwatch.json'))['slug'])" 2>/dev/null || basename "$ROOT")"

LABEL="net.runelite.hubwatch.${SLUG}"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"
INTERVAL=1800
UNINSTALL=0

while [ $# -gt 0 ]; do
	case "$1" in
		--interval)  INTERVAL="$2"; shift 2 ;;
		--uninstall) UNINSTALL=1; shift ;;
		*) printf 'unknown option: %s\n' "$1" >&2; exit 1 ;;
	esac
done

if [ "$UNINSTALL" -eq 1 ]; then
	launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
	rm -f "$PLIST"
	printf 'removed %s\n' "$LABEL"
	exit 0
fi

[ -f "$ROOT/.hubwatch.json" ] || {
	printf 'no .hubwatch.json — run: %s/hub-watch.py --init\n' "$HERE" >&2
	exit 1
}

if ! command -v terminal-notifier >/dev/null 2>&1; then
	cat <<'NOTE'

terminal-notifier is not installed. The watcher will fall back to osascript,
which works but produces a notification you cannot click — so the message has
to carry everything, and it will not open the PR for you.

  brew install terminal-notifier

NOTE
	printf 'Install it now? [y/N] '
	read -r reply
	case "$reply" in
		[yY]*) brew install terminal-notifier ;;
		*)     printf 'continuing with osascript\n' ;;
	esac
fi

mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>${LABEL}</string>

	<key>ProgramArguments</key>
	<array>
		<string>/usr/bin/python3</string>
		<string>${ROOT}/scripts/hub-watch.py</string>
	</array>

	<key>WorkingDirectory</key>
	<string>${ROOT}</string>

	<!-- gh lives in a Homebrew prefix that launchd does not inherit. -->
	<key>EnvironmentVariables</key>
	<dict>
		<key>PATH</key>
		<string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
	</dict>

	<key>StartInterval</key>
	<integer>${INTERVAL}</integer>

	<!-- Fires once at load so a misconfiguration surfaces now, not in
	     half an hour when you have stopped watching for it. -->
	<key>RunAtLoad</key>
	<true/>

	<key>StandardOutPath</key>
	<string>${ROOT}/.hubwatch.log</string>
	<key>StandardErrorPath</key>
	<string>${ROOT}/.hubwatch.log</string>
</dict>
</plist>
PLISTEOF

launchctl bootout "gui/$(id -u)/${LABEL}" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

cat <<DONE

Installed ${LABEL}
  polls every ${INTERVAL}s
  log: ${ROOT}/.hubwatch.log

Prove the alert path before trusting its silence:

  ${HERE}/hub-watch.py --test-notify

A watcher that cannot notify looks exactly like a watcher with nothing to
report, and you find out which one you have at the worst possible moment.

  status:     launchctl list | grep ${LABEL}
  stop:       ${0##*/} --uninstall
  check now:  ${HERE}/hub-watch.py --peek
DONE
