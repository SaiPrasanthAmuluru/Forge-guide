#!/usr/bin/env bash
# doubt.sh - write a doubt down the moment it comes up in a review, so it cannot be dropped silently.
#
# Usage (inside the project's checkout, after review-prep.sh):
#   scripts/doubt.sh add "<file:line - what looks wrong>"   prints the id, D-01, D-02, ...
#   scripts/doubt.sh list
# scripts/verdict-check.sh then fails until every id ends in the review as one of:
#   a finding (the id on the finding or in its text), an entry under "To verify", or
#   "D-01 dismissed: <reason>" (a reason of at least three words).
# Doubts belong to the review in progress and are kept when review-prep.sh runs again.
# Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/_state.sh
. "$here/scripts/_state.sh"
# shellcheck source=scripts/_review_state.sh
. "$here/scripts/_review_state.sh"
d="$(review_current)" || { echo "doubt: no review in progress here; run scripts/review-prep.sh first" >&2; exit 2; }
f="$d/doubts.md"
case "${1:-}" in
  add)
    [ -n "${2:-}" ] && [ "$#" -eq 2 ] || { echo "doubt add: give the doubt as one quoted text" >&2; exit 2; }
    # numbered across all reviews here, so an id never means two doubts when a scope is widened
    n="$(cat "$(review_root)"/*/doubts.md 2>/dev/null | sed -n 's/^D-0*\([0-9][0-9]*\).*/\1/p' | sort -n | tail -n 1)"; id="$(printf 'D-%02d' $(( ${n:-0} + 1 )))"
    echo "noted for the review of ${d##*/}" >&2
    printf '%s\t%s\n' "$id" "$(printf '%s' "$2" | tr '\t\n' '  ')" >> "$f"; echo "$id" ;;
  list) if [ -s "$f" ]; then cat "$f"; else echo "no doubts written down for this review"; fi ;;
  *) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
