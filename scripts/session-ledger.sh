#!/usr/bin/env bash
# session-ledger.sh - one row per agent session in <state>/logs/session-ledger.md, written by an
# adapter's session-end hook, and the report refreshed after every write. Agent-neutral: the hook
# extracts the numbers; this file only stores them.
#
# Usage (inside the project's git checkout):
#   ... | session-ledger.sh add      one tab-separated row on stdin: date, session, project, model,
#                                    wall min, active min, prompts, tool calls, input tokens (incl.
#                                    cache writes), cache reads, output, subagents, subagent tokens,
#                                    total tokens, path (lite|full|review|none), reviews
#                                    ("n / min / tok / calls"), toolkit files read [, cwd ignored].
#                                    A row with the same session id is replaced (resumed sessions).
#   session-ledger.sh refresh        rewrite <state>/logs/metrics.md from all ledgers
#   session-ledger.sh path           print the ledger's path
# Bash 3.2 / BSD safe.
set -u
sdir="$(cd "$(dirname "$0")" && pwd)"   # not "here": _state.sh sets that to the toolkit root
# shellcheck source=scripts/_state.sh disable=SC2154
. "$sdir/_state.sh"
f="$state/logs/session-ledger.md"
refresh() { "$sdir/report-metrics.sh" > "$state/logs/metrics.md.tmp" 2>/dev/null && mv "$state/logs/metrics.md.tmp" "$state/logs/metrics.md"; }
case "${1:-}" in
  add)
    mkdir -p "$state/logs" || exit 1
    if [ ! -f "$f" ]; then
      printf '# Session ledger\n\nWritten automatically at the end of each session. One row per session; the report is in metrics.md.\n\n' > "$f"
      printf '| Date | Session | Project | Model | Wall min | Active min | Prompts | Tool calls | Input tok | Cache read tok | Output tok | Subagents | Subagent tok | Total tok | Path | Reviews (n / min / tok / calls) | Toolkit files read |\n' >> "$f"
      printf '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n' >> "$f"
    fi
    IFS= read -r row || exit 0
    sid="$(printf '%s' "$row" | cut -f2 | tr -cd 'A-Za-z0-9-')"
    [ -n "$sid" ] || exit 1
    line="$(printf '%s' "$row" | tr '|' '/' | awk -F'\t' '{ s = "|"; for (i = 1; i <= 17 && i <= NF; i++) s = s " " $i " |"; print s }')"
    awk -v sid="$sid" -F'|' '!($3 ~ "^ " sid " $")' "$f" > "$f.tmp" && printf '%s\n' "$line" >> "$f.tmp" && mv "$f.tmp" "$f"
    refresh ;;
  refresh) refresh ;;
  path) echo "$f" ;;
  *) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
