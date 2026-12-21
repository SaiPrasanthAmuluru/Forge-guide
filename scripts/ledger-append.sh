#!/usr/bin/env bash
# ledger-append.sh - add one row to logs/token-ledger.md in a single command.
# Usage: ledger-append.sh "<task>" <gen|fix|review|merge|report> <strict|standard|fast> "<~tokens>" <clarif> <regens> "<playbook ids>" "<notes>"
set -eu
[ "$#" -eq 8 ] || { echo "usage: $0 task type mode tokens clarif regens ids notes" >&2; exit 1; }
# shellcheck source=scripts/_state.sh disable=SC2154
. "$(dirname "$0")/_state.sh"
f="$state/logs/token-ledger.md"; state_dirs
if [ ! -f "$f" ]; then
  printf '# Token ledger\n\nAppend-only. See the toolkit README for how to fill it.\n\n| Date | Task | Type | Mode | Tokens (Δ) | Clarif. rounds | Full-file regens | Playbook IDs loaded | Notes |\n|------|------|------|------|-----------|----------------|------------------|---------------------|-------|\n' > "$f"
fi
c() { printf '%s' "$1" | tr '|\n' '/ '; }
printf '| %s | %s | %s | %s | %s | %s | %s | %s | %s |\n' "$(date '+%F %H:%M')" "$(c "$1")" "$2" "$3" "$(c "$4")" "$5" "$6" "$(c "$7")" "$(c "$8")" >> "$f"
echo "ledger row added: $f"
