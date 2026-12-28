#!/usr/bin/env bash
# review-split.sh - opt-in split mode for a pull request too large for one pass (about 40+ files
# to read). Off unless you run it; a normal review never calls it.
#
# Usage:
#   review-split.sh plan <base> <head> [--files N] [--lines N]
#       Shards from diff-scope.sh's READ list: files grouped by module (top two folders), modules
#       packed into shards of at most N files (default 40) and N changed lines (default 1500).
#       HIGH-risk files go first and stay with their module. Prints one "shard <k>: <files...>"
#       line per shard; review each shard in its own pass, saving <shard>.md and <shard>.json.
#   review-split.sh merge <out.md> <shard.json>... [--base B --head H]
#       Merges the shards' findings sidecars: findings deduplicated on file, line and title
#       (case-insensitive), the worst verdict wins (Request changes > Approve with comments >
#       No blocking findings > Approve). Writes <out.md> (findings as one-line entries, the
#       verdict and the JSON comment, so verdict-check.sh can check it) and <out>.json.
# plan also writes the range's stamp (see _review_state.sh). Needs jq. Changes nothing else. Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
[ "$#" -ge 2 ] || { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
cmd="$1"; shift
case "$cmd" in
  plan)
    base="$1"; head="${2:-HEAD}"; shift 2 2>/dev/null || shift $#
    mf=40; ml=1500
    while [ $# -gt 0 ]; do case "$1" in --files) mf="${2:-40}"; shift 2 ;; --lines) ml="${2:-1500}"; shift 2 ;; *) echo "unknown option $1" >&2; exit 2 ;; esac; done
    TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
    "$here/scripts/diff-scope.sh" "$base" "$head" --budget 0 > "$TD/triage" || exit 1
    # the stamp of the whole range, which the merged review is checked against
    # shellcheck source=scripts/_state.sh
    . "$here/scripts/_state.sh"
    # shellcheck source=scripts/_review_state.sh
    . "$here/scripts/_review_state.sh"
    high_files "$TD/triage" > "$TD/high"
    git diff --name-only "$base...$head" > "$TD/files"; : > "$TD/shown"
    review_watch "$head" > "$TD/more"
    write_stamp "$(review_key "$head")" "$(review_key "$base")" "$TD/high" "$TD/files" "$TD/shown" "$TD/more"
    awk -v mf="$mf" -v ml="$ml" '
      /^-- READ/ { r = 1; next }
      /^-- / || /^READ total/ { r = 0 }
      r && /tok  / {
        h = ($1 == "HIGH"); line = $0; sub(/.*tok  /, "", line); sub(/  \[removal only.*$/, "", line)
        n = $0; sub(/^HIGH/, "", n); split(n, f, " "); ch = (f[1] + 0) - (f[2] + 0)
        m = line; if (m ~ /\/[^\/]+\//) { sub(/^/, "", m); split(m, p, "/"); m = p[1] "/" p[2] } else if (m ~ /\//) { sub(/\/.*/, "", m) } else m = "(root)"
        if (!(m in seen)) { seen[m] = 1; order[++nm] = m; mh[m] = 0 }
        files[m] = files[m] " " line; cnt[m]++; lines[m] += (ch < 0 ? -ch : ch) + 0; if (h) mh[m] = 1
      }
      END {
        if (nm == 0) { print "(nothing to read)"; exit }
        # modules with a HIGH file first, keeping their diff-scope order otherwise
        k = 0; for (i = 1; i <= nm; i++) if (mh[order[i]]) o[++k] = order[i]
        for (i = 1; i <= nm; i++) if (!mh[order[i]]) o[++k] = order[i]
        s = 1; sf = 0; sl = 0; out = ""
        for (i = 1; i <= k; i++) {
          m = o[i]
          if (sf > 0 && (sf + cnt[m] > mf || sl + lines[m] > ml)) { print "shard " s ":" out; s++; sf = 0; sl = 0; out = "" }
          out = out files[m]; sf += cnt[m]; sl += lines[m]
        }
        if (sf > 0) print "shard " s ":" out
      }' "$TD/triage"
    ;;
  merge)
    command -v jq >/dev/null 2>&1 || { echo "needs jq" >&2; exit 2; }
    out="$1"; shift; base=""; head=""; js=""
    while [ $# -gt 0 ]; do case "$1" in --base) base="${2:-}"; shift 2 ;; --head) head="${2:-}"; shift 2 ;; *) js="$js
$1"; shift ;; esac; done
    files="$(printf '%s\n' "$js" | sed '/^$/d')"
    [ -n "$files" ] || { echo "give the shards' .json files" >&2; exit 2; }
    printf '%s\n' "$files" | while IFS= read -r f; do jq -e '.verdict and (.findings|type=="array")' "$f" >/dev/null 2>&1 || { echo "not a findings sidecar: $f" >&2; exit 2; }; done || exit 2
    # shellcheck disable=SC2046
    merged="$(printf '%s\n' "$files" | tr '\n' '\0' | xargs -0 jq -s '
      def rank: {"Request changes":4,"Approve with comments":3,"No blocking findings":2,"No findings from this author pass":1,"Approve":0}[.] // 4;
      {verdict: (map(.verdict) | max_by(rank)),
       findings: ([.[].findings[]] | unique_by([(.file|ascii_downcase), .line, (.title|ascii_downcase)])
                  | sort_by({"CRITICAL":0,"HIGH":1,"MEDIUM":2,"LOW":3,"NIT":4}[.severity] // 5))}')" || exit 2
    printf '%s\n' "$merged" > "${out%.md}.json"
    n="$(printf '%s\n' "$files" | wc -l | tr -d ' ')"
    # the shards' own "HIGH read: x/y" statements (<shard>.md beside <shard>.json), added up
    hr="$(printf '%s\n' "$files" | while IFS= read -r f; do grep -Eo 'HIGH read: *[0-9]+ */ *[0-9]+' "${f%.json}.md" 2>/dev/null | tail -n 1; done \
      | tr -d ' ' | sed 's/HIGHread://' | awk -F/ '{ x += $1; y += $2 } END { if (NR) printf ", HIGH read: %d/%d", x, y }')"
    {
      echo "Reviewed: ${base:-?}..${head:-?} | Pass: independent | Mode: strict | Coverage: split into $n shards, merged$hr"
      echo
      echo "## Findings"
      echo
      printf '%s\n' "$merged" | jq -r '.findings[] | "[\(.severity)] \(.file):\(.line) - \(.title)" + (if .waiver then " waiver: \(.waiver)" else "" end)'
      echo
      echo "<!-- forge:end-findings -->"
      echo "## Summary"
      echo
      printf '%s\n' "$merged" | jq -r '.findings | group_by(.severity) | map("\(.[0].severity) \(length)") | join(", ") | if . == "" then "No findings." else . end'
      echo
      echo "Verdict: $(printf '%s\n' "$merged" | jq -r .verdict)"
      echo
      echo "<!-- forge-review-json $(printf '%s\n' "$merged" | jq -c . | sed 's/-->/-- >/g') -->"
    } > "$out"
    echo "merged $n shard(s) into $out ($(printf '%s\n' "$merged" | jq '.findings|length') findings, verdict: $(printf '%s\n' "$merged" | jq -r .verdict))"
    ;;
  *) echo "usage: review-split.sh plan <base> <head> | merge <out.md> <shard.json>..." >&2; exit 2 ;;
esac
