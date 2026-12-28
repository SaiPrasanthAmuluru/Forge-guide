#!/usr/bin/env bash
# ledger-append.sh - add one row to logs/token-ledger.md in a single command.
# Usage: ledger-append.sh "<task>" <gen|fix|review|merge|report|other> <strict|standard|fast> - <clarif> <regens> "<playbook ids>" "<notes>"
# The fourth value is always "-": the tokens are measured from the session's transcript, since the row
# before (_tokens.sh). A typed number is dropped, because typed ones were far off.
# Log failed attempts and guide edits as rows of type "other", so the rows add up to the session.
set -eu
[ "$#" -eq 8 ] || { echo "usage: $0 task type mode tokens clarif regens ids notes" >&2; exit 1; }
# shellcheck source=scripts/_state.sh disable=SC2154
. "$(dirname "$0")/_state.sh"
# shellcheck source=scripts/_tokens.sh
. "$(dirname "$0")/_tokens.sh"
f="$state/logs/token-ledger.md"; state_dirs
if [ ! -f "$f" ]; then
  printf '# Token ledger\n\nAppend-only. See the toolkit README for how to fill it.\n\n| Date | Task | Type | Mode | Tokens (Δ) | Clarif. rounds | Full-file regens | Playbook IDs loaded | Notes |\n|------|------|------|------|-----------|----------------|------------------|---------------------|-------|\n' > "$f"
fi
c() { printf '%s' "$1" | tr '|\n' '/ '; }
tok="$(tokens_since_last ledger "$4")"
printf '| %s | %s | %s | %s | %s | %s | %s | %s | %s |\n' "$(date '+%F %H:%M')" "$(c "$1")" "$2" "$3" "$tok" "$5" "$6" "$(c "$7")" "$(c "$8")" >> "$f"
# lets the stop hook see that this review has its row
if [ "$2" = review ]; then
  # shellcheck source=scripts/_review_state.sh
  . "$(dirname "$0")/_review_state.sh"
  mkdir -p "$(review_root)" && date +%s > "$(review_root)/logged"
fi
echo "ledger row added: $f (tokens: $tok)"
