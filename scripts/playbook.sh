#!/usr/bin/env bash
# playbook.sh
#
# Lean access to playbooks/<stack>.md so an agent never has to read a whole playbook just
# to apply two or three of its entries. The playbook file stays the single source of
# truth (no separate index file to drift out of sync) - this script only slices it.
#
# Usage:
#   scripts/playbook.sh stacks               # which stack playbooks exist, with entry counts
#   scripts/playbook.sh index [stack]        # one line per entry: ID, title, severity
#   scripts/playbook.sh show  <ID>... [-s stack]   # full Seen/Action text of those entries
#   scripts/playbook.sh find  <keyword> [stack]    # entries whose text mentions keyword
#   scripts/playbook.sh suggest "<task>" [stack]   # entries ranked by the task's words (title
#                                                  # hits count 3, body hits 1); top 8 with scores
#   scripts/playbook.sh always [stack]             # ids every review loads: the playbook's
#                                                  # "always-in-review:" comment line
# While a review is in progress (review-prep.sh ran), `show` notes the ids it printed, and
# scripts/verdict-check.sh lets the review cite only those.
#
# `stack` is the playbook file name without .md (e.g. ios-swift). Omit it to search every
# playbook except _template.md.
#
# Portable: plain awk/grep only (works on macOS/BSD and GNU), no gawk extensions.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLAYBOOK_DIR="$REPO_ROOT/playbooks"

usage() {
  sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 2
}

# Resolve the list of playbook files for an optional stack name.
playbook_files() {
  local stack="${1:-}"
  if [ -n "$stack" ]; then
    local f="$PLAYBOOK_DIR/$stack.md"
    [ -f "$f" ] || { echo "no such playbook: $f" >&2; exit 1; }
    echo "$f"
  else
    local f
    for f in "$PLAYBOOK_DIR"/*.md; do
      [ -f "$f" ] || continue
      [ "$(basename "$f")" = "_template.md" ] && continue
      echo "$f"
    done
  fi
}

# Fail up front on an unknown stack (an exit inside the process substitutions below would
# not propagate to this shell's exit status).
require_stack() {
  local stack="${1:-}"
  [ -z "$stack" ] || [ -f "$PLAYBOOK_DIR/$stack.md" ] || { echo "no such playbook: $PLAYBOOK_DIR/$stack.md" >&2; exit 1; }
}

cmd="${1:-}"
[ -n "$cmd" ] || usage
shift

case "$cmd" in
  stacks)
    while IFS= read -r f; do
      printf '%s\t%s entries\n' "$(basename "$f" .md)" "$(grep -c '^### ' "$f" | tr -d ' ')"
    done < <(playbook_files "")
    ;;

  index)
    stack="${1:-}"
    require_stack "$stack"
    while IFS= read -r f; do
      grep '^### ' "$f" | sed 's/^### //'
    done < <(playbook_files "$stack")
    ;;

  show)
    ids=()
    loaded=()
    stack=""
    while [ $# -gt 0 ]; do
      case "$1" in
        -s) stack="${2:-}"; shift 2 ;;
        *)  ids+=("$1"); shift ;;
      esac
    done
    [ "${#ids[@]}" -gt 0 ] || usage
    require_stack "$stack"
    for id in "${ids[@]}"; do
      found=0
      while IFS= read -r f; do
        # Print from the matching "### <ID> " heading up to (not including) the next heading.
        out=$(awk -v id="$id" '
          /^### / { printing = (index($0, "### " id " ") == 1) }
          printing { print }
        ' "$f")
        if [ -n "$out" ]; then
          printf '%s\n\n' "$out"
          found=1
        fi
      done < <(playbook_files "$stack")
      if [ "$found" -eq 1 ]; then loaded+=("$id"); else echo "(no entry with ID $id)" >&2; fi
    done
    # shellcheck source=scripts/_state.sh
    . "$REPO_ROOT/scripts/_state.sh"
    # shellcheck source=scripts/_review_state.sh
    . "$REPO_ROOT/scripts/_review_state.sh"
    if [ "${#loaded[@]}" -gt 0 ] && rdir="$(review_current)"; then
      printf '%s\n' "${loaded[@]}" >> "$rdir/playbook" 2>/dev/null || true
    fi
    ;;

  always)
    require_stack "${1:-}"
    while IFS= read -r f; do
      sed -n 's/^<!-- always-in-review:\(.*\)-->.*/\1/p' "$f" | tr -s ' ' '\n' | sed '/^$/d'
    done < <(playbook_files "${1:-}")
    ;;

  find)
    kw="${1:-}"
    [ -n "$kw" ] || usage
    stack="${2:-}"
    require_stack "$stack"
    while IFS= read -r f; do
      # Whole-word, case-insensitive match (so "sed" does not hit "based"/"used").
      awk -v kw="$kw" '
        function hasword(line, word,   off, pos, start, before, after) {
          line = tolower(line); off = 0
          while ((pos = index(substr(line, off + 1), word)) > 0) {
            start = off + pos
            before = (start == 1) ? "" : substr(line, start - 1, 1)
            after = substr(line, start + length(word), 1)
            if (before !~ /[A-Za-z0-9_]/ && after !~ /[A-Za-z0-9_]/) return 1
            off = start
          }
          return 0
        }
        BEGIN { kw = tolower(kw) }
        /^### / { cur = $0; sub(/^### /, "", cur) }
        cur != "" && !(cur in seen) && hasword($0, kw) { seen[cur] = 1; print cur }
      ' "$f"
    done < <(playbook_files "$stack")
    ;;

  suggest)
    task="${1:-}"
    [ -n "$task" ] || usage
    stack="${2:-}"
    require_stack "$stack"
    while IFS= read -r f; do cat "$f"; done < <(playbook_files "$stack") | awk -v task="$task" '
      BEGIN {
        stop = " the and for with from that this into when then than have will what which where while does should could would about after before over under using used make makes made "
        n = split(tolower(task), raw, /[^a-z0-9_]+/)
        for (i = 1; i <= n; i++) { w = raw[i]; if (length(w) >= 3 && index(stop, " " w " ") == 0 && !(w in want)) { want[w] = 1; nw++ } }
      }
      function score(text, weight,   t, m, i, w) {
        t = tolower(text); m = split(t, ws, /[^a-z0-9_]+/)
        for (i = 1; i <= m; i++) { w = ws[i]; if ((w in want) && !((cur SUBSEP w) in hit)) { hit[cur SUBSEP w] = 1; sc[cur] += weight } }
      }
      /^### / { cur = $0; sub(/^### /, "", cur); order[++ne] = cur; score(cur, 3); next }
      cur != "" { score($0, 1) }
      END {
        if (nw == 0) { print "0\t0\tno usable words in the task; try find <keyword>"; exit }
        for (i = 1; i <= ne; i++) if (sc[order[i]] > 0) printf "%d\t%d\t%s\n", sc[order[i]], i, order[i]
      }' | sort -t "$(printf '\t')" -k1,1nr -k2,2n | head -n 8 | awk -F'\t' '$1 == 0 { print $3; next } { printf "%s  (score %s)\n", $3, $1 } END { if (NR == 0) print "no entry matches; read the stack index instead" }'
    ;;

  *) usage ;;
esac
