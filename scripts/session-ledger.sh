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
#                                    ("n / min / tok / calls"), toolkit files read, context size at the first
#                                    edit / at its largest, fresh tokens per prompt avg / max
#                                    [, cwd ignored].
#                                    A row with the same session id is replaced (resumed sessions).
#   session-ledger.sh add --no-refresh   the same, without rewriting the report (batch callers)
#   session-ledger.sh seen <name> <mark>   record that a transcript was handled (catch-up memory)
#   session-ledger.sh refresh        rewrite <state>/logs/metrics.md from all ledgers
#   session-ledger.sh path | seen-path   print the ledger's or the seen file's path
# Bash 3.2 / BSD safe.
set -u
sdir="$(cd "$(dirname "$0")" && pwd)"   # not "here": _state.sh sets that to the toolkit root
# shellcheck source=scripts/_state.sh disable=SC2154
. "$sdir/_state.sh"
f="$state/logs/session-ledger.md"
seen="$state/logs/.session-seen"
# One writer at a time (sessions can end together); a lock held over ten seconds is taken as
# stale and moved aside atomically, so only one waiter breaks it. A holder that outlived its
# lock may still remove the new one on exit; that needs a holder stuck for ten seconds, and the
# worst case is one interleaved write, so it is accepted.
lock="$state/logs/.session-lock"
take_lock() { state_dirs || exit 1; i=0
  until mkdir "$lock" 2>/dev/null; do
    i=$((i + 1))
    if [ "$i" -gt 50 ]; then mv "$lock" "$lock.stale.$$" 2>/dev/null && rm -rf "$lock.stale.$$"; i=0; fi
    sleep 0.2 2>/dev/null || sleep 1
  done; trap 'rmdir "$lock" 2>/dev/null' EXIT; }
refresh() { tmp="$(mktemp "$state/logs/metrics.XXXXXX")" || return 1
  # errors go to .session-errors (the hook itself stays silent), so a failed refresh can be read
  if "$sdir/report-metrics.sh" > "$tmp" 2>"$state/logs/.session-errors"; then mv "$tmp" "$state/logs/metrics.md"; else rm -f "$tmp"; fi; }
case "${1:-}" in
  add)
    take_lock
    if [ ! -f "$f" ]; then
      printf '# Session ledger\n\nWritten automatically at the end of each session. One row per session; the report is in metrics.md.\n\n' > "$f"
      printf '| Date | Session | Project | Model | Wall min | Active min | Prompts | Tool calls | Input tok | Cache read tok | Output tok | Subagents | Subagent tok | Total tok | Path | Reviews (n / min / tok / calls) | Toolkit files read | Context tok (first edit / largest) | Fresh tok per prompt (avg / max) |\n' >> "$f"
      printf '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n' >> "$f"
    fi
    IFS= read -r row || exit 0
    sid="$(printf '%s' "$row" | cut -f2 | tr -cd 'A-Za-z0-9-')"
    [ -n "$sid" ] || exit 1
    line="$(printf '%s' "$row" | tr '|' '/' | awk -F'\t' '{ s = "|"; for (i = 1; i <= 19 && i <= NF; i++) s = s " " $i " |"; print s }')"
    tmp="$(mktemp "$f.XXXXXX")" || exit 1
    { awk -v sid="$sid" -F'|' '!($3 ~ "^ " sid " $")' "$f" && printf '%s\n' "$line"; } > "$tmp" && mv "$tmp" "$f" || { rm -f "$tmp"; exit 1; }
    # a ledger from before the last two columns gets them in its heading; its old rows stay short
    if ! grep -q '^| Date .*Context tok' "$f"; then tmp="$(mktemp "$f.XXXXXX")" && awk '/^\| Date / { print $0 " Context tok (first edit / largest) | Fresh tok per prompt (avg / max) |"; next } /^\|---/ && !d { d = 1; print $0 "---|---|"; next } { print }' "$f" > "$tmp" && mv "$tmp" "$f"; fi
    [ "${2:-}" = --no-refresh ] || refresh ;;
  seen)   # seen <transcript name> <mark>: remember a transcript was handled in that state
    take_lock; touch "$seen"; tmp="$(mktemp "$seen.XXXXXX")" || exit 1
    { awk -v n="${2:-}" '$1 != n' "$seen"; printf '%s %s\n' "${2:-}" "${3:-}"; } > "$tmp" && mv "$tmp" "$seen" ;;
  refresh) take_lock; refresh ;;
  seen-path) echo "$seen" ;;
  path) echo "$f" ;;
  *) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
