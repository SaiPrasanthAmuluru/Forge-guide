# shellcheck shell=bash disable=SC2034
# _excludes.sh - sourced by the scripts that search the code. Reads context/search-excludes.txt and the
# project's own <state>/search-excludes.txt, and sets
#   EXCLUDE_NAMES  the folder names, one per line
#   VENDOR         an extended regex that matches a path inside one of them, also at the start of a "path:line:text" line
# Works on its own: it does not need _state.sh and creates nothing.
ex_home_="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
ex_proj_="${FORGE_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
ex_own_="${FORGE_STATE:-$ex_proj_/.forge}/search-excludes.txt"; [ -f "$ex_own_" ] || ex_own_=/dev/null
EXCLUDE_NAMES="$(cat "$ex_home_/context/search-excludes.txt" "$ex_own_" 2>/dev/null | awk '
  { sub(/#.*/, ""); gsub(/^[ \t]+|[ \t\/\r]+$/, "") } $0 == "" { next }
  /^!/ { off[substr($0, 2)] = 1; next }
  !($0 in seen) { seen[$0] = 1; o[++n] = $0 }
  END { for (i = 1; i <= n; i++) if (!(o[i] in off)) print o[i] }')"
VENDOR="$(printf '%s\n' "$EXCLUDE_NAMES" | sed 's/[][\\.^$+?(){}|]/\\&/g; s/\*/[^\/]*/g' | awk 'NF { s = s (s == "" ? "" : "|") $0 } END { if (s == "") print "^$"; else print "^([^:]*/)?(" s ")/" }')"
