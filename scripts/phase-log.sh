#!/usr/bin/env bash
# phase-log.sh - one row per internal phase of a task, so you can see WHERE tokens went.
# Usage: phase-log.sh "<task>" <phase> - <files-read> "<why more context was needed or ->" "<notes>"
# phase: map | flow | questions | scans | generate | self-check | review | rework | report | other
# The "-" stands for the tokens, measured from the transcript since the last phase row (_tokens.sh);
# a typed number is dropped.
set -eu
[ "$#" -eq 6 ] || { sed -n 2,7p "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }
case "$2" in map|flow|questions|scans|generate|self-check|review|rework|report|other) ;;
  *) echo "phase must be: map flow questions scans generate self-check review rework report other" >&2; exit 1;; esac
# shellcheck source=scripts/_state.sh disable=SC2154
. "$(dirname "$0")/_state.sh"
# shellcheck source=scripts/_tokens.sh
. "$(dirname "$0")/_tokens.sh"
f="$state/logs/phase-ledger.md"; state_dirs
[ -f "$f" ] || printf '# Phase ledger\n\nAppend-only. One row per phase of a task. Read by scripts/report-metrics.sh.\n\n| Date | Task | Phase | Tokens (Δ) | Files read | Why more context was needed | Notes |\n|------|------|-------|-----------|-----------|-----------------------------|-------|\n' > "$f"
tok="$(tokens_since_last phase "$3")"
printf '| %s | %s | %s | %s | %s | %s | %s |\n' "$(date '+%F %H:%M')" "$(clean "$1")" "$2" "$tok" "$(clean "$4")" "$(clean "$5")" "$(clean "$6")" >> "$f"
echo "phase row added: $f (tokens: $tok)"
