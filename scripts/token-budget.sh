#!/usr/bin/env bash
# token-budget.sh - what each load path costs in tokens before the agent reads any project file.
# Profiles come from context/load-profiles.txt (profile, budget, files; FORGE_LOAD_PROFILES
# names another file). Tokens are estimated as
# bytes / 4; use the model's own tokenizer for exact numbers.
#
# Usage: token-budget.sh [--check] [--base <rev>]
#   --check       exit 1 when a profile is over its budget
#   --base <rev>  also show the same profiles at <rev> (files missing there count as 0), e.g.
#                 the release before, to report what a change saved
# A profiled file that does not exist fails --check. Paths may not contain spaces.
# Read-only. Bash 3.2 / BSD safe.
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"; cd "$root" || exit 2
check=0; base=""
while [ $# -gt 0 ]; do case "$1" in --check) check=1; shift ;; --base) base="${2:-}"; shift 2 ;; *) echo "unknown option $1" >&2; exit 2 ;; esac; done
[ -z "$base" ] || git rev-parse -q --verify "$base^{commit}" >/dev/null || { echo "unknown revision $base" >&2; exit 2; }
size_now() { if [ -f "$1" ]; then wc -c < "$1" | tr -d ' '; else echo 0; fi; }
size_at() { n="$(git show "$base:$1" 2>/dev/null | wc -c | tr -d ' ')"; echo "${n:-0}"; }
fail=0; out="$(mktemp)"; trap 'rm -f "$out"' EXIT
if [ -n "$base" ]; then printf '%-20s %8s %8s %8s %7s\n' profile "at $(git rev-parse --short "$base")" now saved budget
else printf '%-20s %8s %7s\n' profile tokens budget; fi
prof="${FORGE_LOAD_PROFILES:-context/load-profiles.txt}"; [ -f "$prof" ] || { echo "no profile file $prof" >&2; exit 2; }
grep -v '^#' "$prof" | grep -v '^$' | while IFS="$(printf '\t')" read -r name budget files; do
  now=0; then_=0
  for f in $files; do
    [ -f "$f" ] || { echo "$name: missing $f (a profiled file was moved or deleted)"; echo over; }
    now=$(( now + $(size_now "$f") )); [ -n "$base" ] && then_=$(( then_ + $(size_at "$f") ))
  done
  tn=$(( (now + 3) / 4 )); tt=$(( (then_ + 3) / 4 ))
  mark=""; [ "$tn" -le "$budget" ] || mark="  OVER"
  if [ -n "$base" ]; then printf '%-20s %8d %8d %8d %7d%s\n' "$name" "$tt" "$tn" $(( tt - tn )) "$budget" "$mark"
  else printf '%-20s %8d %7d%s\n' "$name" "$tn" "$budget" "$mark"; fi
  [ -z "$mark" ] || echo over
done > "$out" 2>&1 || true
grep -v '^over$' "$out"
grep -qx over "$out" && fail=1
[ "$check" = 1 ] && [ "$fail" = 1 ] && { echo "token budget exceeded: trim the files of the profile marked OVER"; exit 1; }
exit 0
