#!/usr/bin/env bash
#
# Summarize a Java Flight Recorder (.jfr) recording from scripts/dev-loader.sh,
# broken down per plugin package (com.vinnyvangogh.<plugin>) plus all other code.
#
#   scripts/perf-summary.sh                    summarize the newest recording in .perf/
#   scripts/perf-summary.sh path/to/file.jfr   summarize a specific recording
#   scripts/perf-summary.sh --latest           same as no file argument
#   scripts/perf-summary.sh --edt-stall-ms 100 override EDT stall budget (default 100 ms)
#   scripts/perf-summary.sh --top 5            top N hot methods per plugin (default 5)
#   scripts/perf-summary.sh --package-prefix P plugin package prefix (default com.vinnyvangogh)
#
# Uses the installed JDK's jdk.jfr API (Java 11+). Checks that jfr is available
# and says so if not.

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
PERF_DIR="${DEV_LOADER_PERF_DIR:-$REPO_ROOT/.perf}"
SUMMARY_JAVA="$HERE/perf/JfrSummary.java"

die() { printf 'perf-summary: %s\n' "$*" >&2; exit 1; }

usage() {
	sed -n '3,13s/^# \{0,1\}//p' "$0"
}

find_java() {
	if [ -n "${DEV_LOADER_JAVA:-}" ]; then
		[ -x "$DEV_LOADER_JAVA" ] && { printf '%s' "$DEV_LOADER_JAVA"; return 0; }
		command -v "$DEV_LOADER_JAVA" 2>/dev/null && return 0
		return 1
	fi
	if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then
		printf '%s' "$JAVA_HOME/bin/java"
		return 0
	fi
	command -v java 2>/dev/null
}

find_jfr() {
	local java_bin=$1 java_home
	if [ -n "${DEV_LOADER_JFR:-}" ]; then
		[ -x "$DEV_LOADER_JFR" ] && { printf '%s' "$DEV_LOADER_JFR"; return 0; }
		command -v "$DEV_LOADER_JFR" 2>/dev/null && return 0
		return 1
	fi
	command -v jfr 2>/dev/null && return 0
	if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/jfr" ]; then
		printf '%s' "$JAVA_HOME/bin/jfr"
		return 0
	fi
	# On macOS /usr/bin/java dispatches to the active JDK while /usr/bin/jfr
	# does not exist; ask java itself for java.home.
	java_home=$("$java_bin" -XshowSettings:properties -version 2>&1 |
		sed -n 's/^[[:space:]]*java\.home[[:space:]]*=[[:space:]]*//p' | head -n 1)
	if [ -n "$java_home" ] && [ -x "$java_home/bin/jfr" ]; then
		printf '%s' "$java_home/bin/jfr"
		return 0
	fi
	return 1
}

latest_recording() {
	local f best=""
	[ -d "$PERF_DIR" ] || return 1
	for f in "$PERF_DIR"/*.jfr; do
		[ -f "$f" ] || continue
		if [ -z "$best" ] || [ "$f" -nt "$best" ]; then
			best=$f
		fi
	done
	[ -n "$best" ] || return 1
	printf '%s' "$best"
}

main() {
	local file="" latest=0
	local -a pass=()

	while [ $# -gt 0 ]; do
		case "$1" in
		-h | --help) usage; exit 0 ;;
		--latest) latest=1 ;;
		--package-prefix | --edt-stall-ms | --client-avg-ms | --overlay-p95-ms | --top)
			[ $# -ge 2 ] || die "$1 requires a value"
			pass+=("$1" "$2")
			shift
			;;
		--package-prefix=* | --edt-stall-ms=* | --client-avg-ms=* | --overlay-p95-ms=* | --top=*)
			pass+=("${1%%=*}" "${1#*=}")
			;;
		-*) die "unknown option: $1 (try --help)" ;;
		*)
			[ -z "$file" ] || die "unexpected extra argument: $1"
			file=$1
			;;
		esac
		shift
	done

	if [ "$latest" = 1 ] || [ -z "$file" ]; then
		file=$(latest_recording) || die "no .jfr recordings found in $PERF_DIR (run scripts/dev-loader.sh first, or pass a .jfr path)"
	fi
	[ -f "$file" ] || die "recording not found: $file"
	[ -f "$SUMMARY_JAVA" ] || die "missing analyzer: $SUMMARY_JAVA"

	local java_bin jfr_bin
	java_bin=$(find_java) || die "java is not installed (Java Flight Recorder requires JDK 11+)"
	jfr_bin=$(find_jfr "$java_bin") || die "Java Flight Recorder (jfr) is not available with the installed JDK ($java_bin). Install JDK 11+ or set JAVA_HOME."
	[ -n "$jfr_bin" ] || die "Java Flight Recorder (jfr) is not available with the installed JDK ($java_bin)."

	if [ "${#pass[@]}" -gt 0 ]; then
		exec "$java_bin" "$SUMMARY_JAVA" "$file" "${pass[@]}"
	else
		exec "$java_bin" "$SUMMARY_JAVA" "$file"
	fi
}

main "$@"
