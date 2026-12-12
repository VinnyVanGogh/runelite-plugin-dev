#!/usr/bin/env bash
# Tests for scripts/build-ship-dev-profile.sh. Plain shell:
#
#   tests/build-ship-dev-profile.test.sh
#
# Everything lives in a temp dir: fake plugin repos with just enough Java to
# read, fake exported profiles. The real ~/.runelite and share are never read.

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../scripts/build-ship-dev-profile.sh"
PASSED=0
FAILED=0
CURRENT=""

fail() { printf '    FAIL: %s\n' "$1"; FAILED=$((FAILED + 1)); }
check() { local what=$1; shift; "$@" || fail "$CURRENT: $what"; }
contains() { case "$1" in *"$2"*) return 0 ;; esac; printf '      missing: %s\n' "$2"; return 1; }
lacks() { case "$1" in *"$2"*) printf '      unexpected: %s\n' "$2"; return 1 ;; esac; return 0; }
has_line() { grep -qxF -- "$2" "$1" || { printf '      missing line: %s\n' "$2"; return 1; }; }
no_line() { ! grep -qxF -- "$2" "$1" || { printf '      unexpected line: %s\n' "$2"; return 1; }; }
no_key() { ! grep -q -- "^$2=" "$1" || { printf '      unexpected key: %s\n' "$2"; return 1; }; }

mkplugin() { # mkplugin <repo dir> <java file body>
	mkdir -p "$1/src/main/java/x"
	printf '%s\n' "$2" > "$1/src/main/java/x/Plugin.java"
}

setup() {
	T="$(mktemp -d "${TMPDIR:-/tmp}/ship-dev-test.XXXXXX")"
	export HOME="$T/home"
	mkdir -p "$HOME"
	P="$T/plugins"
	unset DEV_LOADER_SHARE_DIR RL_SHARE_DIR
	mkplugin "$P/group-ironman-plugin" '@ConfigGroup("groupironman")
public interface GimConfig extends Config { @ConfigItem(keyName = "discordWebhook", name = "Webhook", description = "d") default String hook() { return ""; } }
@PluginDescriptor(name = "GIM Utilities")
public class GroupIronmanPlugin extends Plugin {}'
	mkplugin "$P/combat-vitals-plugin" '@ConfigGroup(CvConfig.GROUP)
public interface CvConfig extends Config {
  String GROUP = "combatvitals";
  @ConfigItem(
    keyName = "alertFollowGameVolume",
    name = "Follow game volume",
    description = "follow the game"
  )
  default boolean followGameVolume() { return true; }
}
@PluginDescriptor(name = "Combat & Skilling Vitals", configName = "CvCustom")
public class CombatVitalsPlugin extends Plugin {}'
	mkplugin "$P/questpath-plugin" '@ConfigGroup("questpath")
@PluginDescriptor(name = "Quest Route")
public class QuestPathPlugin extends Plugin {}'
	mkplugin "$P/bank-views-plugin" '@ConfigGroup("bankviews")
@PluginDescriptor(name = "Bank Views")
public class BankViewsPlugin extends Plugin {}'
	mkplugin "$P/return-sets-plugin" '@ConfigGroup("returnsets")
@PluginDescriptor(name = "Return Sets")
public class ReturnSetsPlugin extends Plugin {}'
	mkplugin "$P/player-compare-plugin" '@ConfigGroup("playercompare")
@PluginDescriptor(name = "Player Compare")
public class PlayerComparePlugin extends Plugin {}'
	mkplugin "$P/build-guard-plugin" '@ConfigGroup("buildguard")
@PluginDescriptor(name = "Build Guard")
public class BuildGuardPlugin extends Plugin {}'

	cat > "$T/board.properties" <<'EOF'
# the Board
groupironman.discordWebhook=https://discord.example/api/webhooks/SECRET-HOOK-123
groupironman.memberName=BOARD-GIM-VALUE
combatvitals.alertFollowGameVolume=true
combatvitals.volume=BOARD-CV-VOLUME
combatvitals.skillingSessionCount=SESSION-COUNT-OURS
combatvitals.skillingSessionReset=SESSION-RESET-OURS
combatvitals.autoResetSession=AUTO-RESET-OURS
groupironman.pairingToken=PAIRING-TOKEN-SECRET
questpath.theme=BOARD-QR
runelite.groupironmanplugin=false
runelite.cvcustom=false
runelite.questpathplugin=true
runelite.attackstylesplugin=BOARD-CORE-LOSES
runelite.gamesize=BOARD-WINDOW
hiscore.lookupkey=BOARD-HISCORE
groupironman.rsprofile.AbCd.vault=ACCOUNT-SCOPED-VALUE
rsprofile.rsprofile.AbCd.displayName=ACCOUNT-NAME-VALUE
rsprofile.rsprofile.AbCd.accountHash=ACCOUNT-HASH-VALUE
somehub.apiToken=TOKEN-VALUE-BOARD
EOF
	cat > "$T/base.properties" <<'EOF'
groupironman.memberName=BASE-GIM-VALUE-SHOULD-LOSE
questpath.theme=BASE-QR-SHOULD-LOSE
runelite.attackstylesplugin=BASE-CORE-WINS
runelite.gamesize=BASE-WINDOW-WINS
hiscore.lookupkey=BASE-HISCORE-WINS
dink.webhookUrl=BASE-DINK-HOOK
mouse.sessionId=SESSION-VALUE-BASE
rsprofile.rsprofile.ZzZz.displayName=OTHER-NAME-VALUE
EOF
	OUTD="$T/private"
}

run() { # run <args...>: leaves $OUTPUT and $RC
	OUTPUT=$(bash "$SCRIPT" --plugins-dir "$P" --out-dir "$OUTD" "$@" 2>&1)
	RC=$?
}

teardown() { rm -rf "$T"; }

it() { CURRENT=$1; local before=$FAILED; setup; "$1"; teardown; [ "$FAILED" = "$before" ] && { PASSED=$((PASSED + 1)); printf '  ok   %s\n' "$1"; } || printf '  FAIL %s\n' "$1"; }

# ------------------------------------------------------------------ tests

t_merge_precedence() {
	run --board "$T/board.properties" --base "$T/base.properties"
	check "exit 0" [ "$RC" = 0 ]
	local f="$OUTD/ship-dev.properties"
	check "ours from board" has_line "$f" "groupironman.memberName=BOARD-GIM-VALUE"
	check "ours not from base" no_line "$f" "groupironman.memberName=BASE-GIM-VALUE-SHOULD-LOSE"
	check "questpath from board" has_line "$f" "questpath.theme=BOARD-QR"
	check "core from base" has_line "$f" "runelite.attackstylesplugin=BASE-CORE-WINS"
	check "layout from base" has_line "$f" "runelite.gamesize=BASE-WINDOW-WINS"
	check "hub plugin from base" has_line "$f" "hiscore.lookupkey=BASE-HISCORE-WINS"
	check "hub webhook of the other player comes along" has_line "$f" "dink.webhookUrl=BASE-DINK-HOOK"
	check "board core key dropped" no_key "$f" "runelite.attackstylesplugin=BOARD-CORE-LOSES"
}

t_no_base_uses_board_for_the_rest() {
	run --board "$T/board.properties"
	check "exit 0" [ "$RC" = 0 ]
	check "core from board" has_line "$OUTD/ship-dev.properties" "runelite.gamesize=BOARD-WINDOW"
	check "board core plugin key" has_line "$OUTD/ship-dev.properties" "runelite.attackstylesplugin=BOARD-CORE-LOSES"
}

t_exclusions() {
	run --board "$T/board.properties" --base "$T/base.properties"
	local f="$OUTD/ship-dev.properties"
	check "rsprofile metadata (board)" no_key "$f" "rsprofile.rsprofile.AbCd.displayName"
	check "rsprofile metadata (base)" no_key "$f" "rsprofile.rsprofile.ZzZz.displayName"
	check "accountHash" no_key "$f" "rsprofile.rsprofile.AbCd.accountHash"
	check "account-scoped key of our plugin" no_key "$f" "groupironman.rsprofile.AbCd.vault"
	check "token key" no_key "$f" "somehub.apiToken"
	check "session key" no_key "$f" "mouse.sessionId"
	check "pairing secret of ours stays out" no_key "$f" "groupironman.pairingToken"
	check "pairing secret is listed" contains "$OUTPUT" "[pairing-secret] groupironman.pairingToken"
	check "no rsprofile anywhere" lacks "$(cat "$f")" "rsprofile"
	check "names are listed" contains "$OUTPUT" "[rsprofile-metadata] rsprofile.rsprofile.AbCd.displayName"
	check "names are listed (scoped)" contains "$OUTPUT" "[rsprofile-scoped] groupironman.rsprofile.AbCd.vault"
	check "names are listed (credential)" contains "$OUTPUT" "[credential-or-identity-name] somehub.apiToken"
	check "webhook of ours is NOT excluded" has_line "$f" "groupironman.discordWebhook=https://discord.example/api/webhooks/SECRET-HOOK-123"
	check "webhook key not listed as excluded" lacks "$OUTPUT" "] groupironman.discordWebhook"
	check "our session keys kept" has_line "$f" "combatvitals.skillingSessionCount=SESSION-COUNT-OURS"
	check "our session reset kept" has_line "$f" "combatvitals.skillingSessionReset=SESSION-RESET-OURS"
	check "our autoResetSession kept" has_line "$f" "combatvitals.autoResetSession=AUTO-RESET-OURS"
	check "our session keys not listed as excluded" lacks "$OUTPUT" "] combatvitals."
}

t_override_applied() {
	run --board "$T/board.properties" --base "$T/base.properties"
	check "follow game volume off" has_line "$OUTD/ship-dev.properties" "combatvitals.alertFollowGameVolume=false"
	check "only once" [ "$(grep -c '^combatvitals.alertFollowGameVolume=' "$OUTD/ship-dev.properties")" = 1 ]
	check "reported" contains "$OUTPUT" "Override applied: combatvitals.alertFollowGameVolume"
	# absent in the Board's export: still set
	grep -v alertFollowGameVolume "$T/board.properties" > "$T/b2.properties"
	run --board "$T/b2.properties"
	check "added when absent" has_line "$OUTD/ship-dev.properties" "combatvitals.alertFollowGameVolume=false"
}

t_all_our_plugins_on() {
	run --board "$T/board.properties" --base "$T/base.properties"
	local f="$OUTD/ship-dev.properties" n
	check "disabled in board -> on" has_line "$f" "runelite.groupironmanplugin=true"
	check "configName used, lowercased" has_line "$f" "runelite.cvcustom=true"
	check "default class name not used when configName set" no_key "$f" "runelite.combatvitalsplugin"
	for n in bankviewsplugin returnsetsplugin playercompareplugin buildguardplugin questpathplugin; do
		check "$n on" has_line "$f" "runelite.$n=true"
	done
}

t_values_never_printed() {
	run --board "$T/board.properties" --base "$T/base.properties"
	local v
	for v in SECRET-HOOK-123 BOARD-GIM-VALUE BASE-CORE-WINS ACCOUNT-HASH-VALUE ACCOUNT-NAME-VALUE TOKEN-VALUE-BOARD SESSION-VALUE-BASE BASE-DINK-HOOK PAIRING-TOKEN-SECRET; do
		check "$v not printed" lacks "$OUTPUT" "$v"
	done
	run --board "$T/board.properties" --base "$T/base.properties" --dry-run
	for v in SECRET-HOOK-123 BOARD-GIM-VALUE BASE-CORE-WINS ACCOUNT-HASH-VALUE TOKEN-VALUE-BOARD SESSION-VALUE-BASE; do
		check "dry-run: $v not printed" lacks "$OUTPUT" "$v"
	done
}

t_dry_run() {
	run --board "$T/board.properties" --base "$T/base.properties" --dry-run
	check "exit 0" [ "$RC" = 0 ]
	check "writes nothing" [ ! -e "$OUTD" ]
	check "counts per group" contains "$OUTPUT" "groupironman"
	check "counts shown" contains "$OUTPUT" "Keys per config group"
	check "excluded list" contains "$OUTPUT" "Excluded key names"
	check "says nothing written" contains "$OUTPUT" "Dry run: nothing written"
}

t_private_output() {
	run --board "$T/board.properties"
	check "file 600" [ "$(stat -f '%Lp' "$OUTD/ship-dev.properties")" = 600 ]
	check "folder 700" [ "$(stat -f '%Lp' "$OUTD")" = 700 ]
	check "import steps" contains "$OUTPUT" "Profiles -> Import"
	mkdir -p "$T/share/plugins"
	DEV_LOADER_SHARE_DIR="$T/share" run --board "$T/board.properties" --out-dir "$T/share/plugins/out"
	check "refuses a folder inside the share" [ "$RC" != 0 ]
	check "says why" contains "$OUTPUT" "inside the share folder"
	check "share subfolder never created" [ ! -e "$T/share/plugins/out" ]
	run --board "$T/board.properties" --out-dir /Users/Shared/ship-dev-test-never
	check "refuses /Users/Shared" [ "$RC" != 0 ]
	check "never created" [ ! -e /Users/Shared/ship-dev-test-never ]
}

# RUNELITE-817: the Board's dragged sidebar order rides through byte-for-byte,
# from the Board export only, even when the base export has its own.
t_sidebar_keys_carried_byte_for_byte() {
	local order='runelite.sidebarOrder=net.runelite.client.plugins.config.Top,B\:1,  spaced'
	local side='runelite.sidebarSide=RIGHT'
	local fav='sidebarfavorites.favoritesV1={"version"\:2,"favorites"\:[{"i"\:1}]}'
	printf '%s\n%s\n%s\n' "$order" "$side" "$fav" >> "$T/board.properties"
	printf 'runelite.sidebarOrder=BASE-ORDER-SHOULD-LOSE\nrunelite.sidebarSide=LEFT\nsidebarfavorites.favoritesV1=BASE-FAV\n' >> "$T/base.properties"
	run --board "$T/board.properties" --base "$T/base.properties"
	check "exit 0" [ "$RC" = 0 ]
	local f="$OUTD/ship-dev.properties"
	check "order" has_line "$f" "$order"
	check "side" has_line "$f" "$side"
	check "favorites" has_line "$f" "$fav"
	check "base order lost" no_line "$f" "runelite.sidebarOrder=BASE-ORDER-SHOULD-LOSE"
	check "base side lost" no_line "$f" "runelite.sidebarSide=LEFT"
	check "base favorites lost" no_line "$f" "sidebarfavorites.favoritesV1=BASE-FAV"
	check "keys not listed as excluded" lacks "$OUTPUT" "[credential-or-identity-name] runelite.sidebar"
}

t_missing_plugin() {
	rm -rf "$P/build-guard-plugin"
	run --board "$T/board.properties"
	check "fails" [ "$RC" != 0 ]
	check "names it" contains "$OUTPUT" "build-guard"
	run --board "$T/board.properties" --allow-missing
	check "allow-missing passes" [ "$RC" = 0 ]
	check "warns" contains "$OUTPUT" "WARNING"
}

t_override_target_missing_fails() {
	mkplugin "$P/combat-vitals-plugin" '@ConfigGroup("combatvitals")
@PluginDescriptor(name = "CV")
public class CombatVitalsPlugin extends Plugin {}'
	run --board "$T/board.properties"
	check "fails when the item is not in source" [ "$RC" != 0 ]
	check "says which" contains "$OUTPUT" "Follow game volume"
}

t_bad_input() {
	run --board "$T/nope.properties"
	check "missing file" [ "$RC" != 0 ]
	run
	check "no --board" [ "$RC" != 0 ]
}

for t in t_merge_precedence t_no_base_uses_board_for_the_rest t_exclusions t_override_applied \
	t_all_our_plugins_on t_values_never_printed t_dry_run t_private_output t_missing_plugin \
	t_override_target_missing_fails t_bad_input t_sidebar_keys_carried_byte_for_byte; do
	it "$t"
done

printf '\n%d passed, %d failed\n' "$PASSED" "$FAILED"
[ "$FAILED" = 0 ]
