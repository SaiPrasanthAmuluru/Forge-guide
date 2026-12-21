#!/usr/bin/env bash
# waive.sh - record or list waivers for MEDIUM review findings (CRITICAL and HIGH are never waived).
#
# Usage: scripts/waive.sh add --file <path> --title <finding title> --reason <why> [--expires YYYY-MM-DD] [--log FILE]
#        scripts/waive.sh list [--log FILE]
# add appends a row to the suppressions log and prints the new id (W-001, W-002, ...). Put
# "waiver: W-001" on the finding in the review; scripts/verdict-check.sh then counts it as waived
# only if the id is in the log with the same file and title and has not expired.
# Default log: logs/suppressions.md when run from the toolkit itself, else .forge/logs/suppressions.md
# in the current project (created on first use). Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
cmd="${1:-}"; [ $# -gt 0 ] && shift
file=""; title=""; reason=""; expires=""; log=""
while [ $# -gt 0 ]; do
  case "$1" in
    --file) file="${2:-}"; shift 2 ;;
    --title) title="${2:-}"; shift 2 ;;
    --reason) reason="${2:-}"; shift 2 ;;
    --expires) expires="${2:-}"; shift 2 ;;
    --log) log="${2:-}"; shift 2 ;;
    *) echo "waive: unknown argument $1" >&2; exit 2 ;;
  esac
done
if [ -z "$log" ]; then
  if [ "$(pwd -P)" = "$(cd "$here" && pwd -P)" ]; then log="$here/logs/suppressions.md"; else log=".forge/logs/suppressions.md"; fi
fi
header() {
  # shellcheck source=scripts/_state.sh
  case "$log" in .forge/*) ( . "$here/scripts/_state.sh"; state_dirs ) ;; esac
  mkdir -p "$(dirname "$log")"
  cat > "$log" <<'EOF'
# Suppressions

Waivers for MEDIUM findings, written by `scripts/waive.sh`. CRITICAL and HIGH are never waived.
A finding is waived only when it carries `waiver: <id>` and the row below matches its file and
title and has not expired (`scripts/verdict-check.sh` checks this).

| Waiver | File | Finding title | Reason | Added | Expires |
|--------|------|---------------|--------|-------|---------|
EOF
}
case "$cmd" in
  add)
    [ -n "$file" ] && [ -n "$title" ] && [ -n "$reason" ] || { echo "waive add: --file, --title and --reason are required" >&2; exit 2; }
    case "$file$title$reason" in *"|"*) echo "waive add: '|' is not allowed in the values" >&2; exit 2 ;; esac
    if [ -n "$expires" ]; then printf '%s' "$expires" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' || { echo "waive add: --expires must be YYYY-MM-DD" >&2; exit 2; }; fi
    grep -q '^| Waiver |' "$log" 2>/dev/null || { [ -s "$log" ] && grep -q '^| *W-[0-9]' "$log" || header; }
    last="$(sed -n 's/^| *W-\([0-9][0-9]*\) *|.*/\1/p' "$log" | sed 's/^0*//' | sort -n | tail -1)"
    id="$(printf 'W-%03d' $(( ${last:-0} + 1 )))"
    printf '| %s | %s | %s | %s | %s | %s |\n' "$id" "${file#./}" "$title" "$reason" "$(date +%Y-%m-%d)" "${expires:--}" >> "$log"
    echo "$id"
    ;;
  list)
    [ -f "$log" ] || { echo "no waivers yet ($log)"; exit 0; }
    today="$(date +%Y-%m-%d)"
    grep -E '^\| *W-[0-9]+' "$log" | awk -F'|' -v t="$today" '{ e=$7; gsub(/ /,"",e); s=(e!="" && e!="-" && e<t) ? "  [expired]" : ""; print $0 s }'
    ;;
  *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
