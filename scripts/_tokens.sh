# shellcheck shell=bash disable=SC2154
# _tokens.sh - sourced after _state.sh. tokens_since_last <ledger|phase> <typed value>: the fresh tokens
# used since the last row of that kind in this session, or "-" when no adapter can measure them.
# An adapter measures with adapters/<agent>/tokens-now.sh, which prints "<session> <total so far>".
tokens_since_last() {
  tl_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; tl_now=""
  for tl_a in "$tl_root"/adapters/*/tokens-now.sh; do [ -x "$tl_a" ] && tl_now="$("$tl_a" 2>/dev/null)" && [ -n "$tl_now" ] && break; done
  case "$2" in *[0-9]*) echo "note: '$2' was typed, not measured, so it is not recorded" >&2 ;; esac
  case "$tl_now" in *' '[0-9]*) ;; *) echo -; return 0 ;; esac
  tl_sid="${tl_now% *}"; tl_sum="${tl_now##* }"; tl_f="$state/logs/.tokens-seen"
  tl_old="$(awk -v k="$1" -v s="$tl_sid" '$1 == k && $2 == s { v = $3 } END { print v + 0 }' "$tl_f" 2>/dev/null)"
  { awk -v k="$1" -v s="$tl_sid" '!($1 == k && $2 == s)' "$tl_f" 2>/dev/null | tail -n 200; printf '%s %s %s\n' "$1" "$tl_sid" "$tl_sum"; } > "$tl_f.$$" && mv "$tl_f.$$" "$tl_f"
  echo $(( tl_sum - ${tl_old:-0} ))
}
