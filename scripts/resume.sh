#!/usr/bin/env bash
# resume.sh - where the work stands, in under 1,500 tokens: task, last decision, changed files, open
# findings, next step. For a fresh session, or after the context was compacted.
#
# Usage (inside the project's git checkout):
#   scripts/resume.sh               the project's current task (<state>/session-state.md)
#   scripts/resume.sh <name>        a piece of work of its own, e.g. a pull request: pr-123
#                                   (<state>/resume/pr-123.md)
#   scripts/resume.sh init [name]   create that state file from the template; prints its path
#   scripts/resume.sh list
# The state file is a handoff note the agent keeps short and overwrites; everything else is read from
# git, the newest saved review and the doubts of the review in progress. Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "Run this inside the project's git checkout." >&2; exit 2; }
# shellcheck source=scripts/_state.sh
. "$here/scripts/_state.sh"
# shellcheck source=scripts/_review_state.sh
. "$here/scripts/_review_state.sh"
cmd=show
case "${1:-}" in -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; init|list) cmd="$1"; shift ;; esac
name="${1:-}"; case "$name" in *[!A-Za-z0-9._-]*|.*|-*) echo "resume: a name has letters, digits, '.', '_' or '-'" >&2; exit 2 ;; esac
f="$state/session-state.md"; [ -z "$name" ] || f="$state/resume/$name.md"
if [ "$cmd" = list ]; then for r in "$state"/resume/*.md; do [ -f "$r" ] && basename "$r" .md; done; exit 0; fi
if [ "$cmd" = init ]; then
  [ ! -e "$f" ] || { echo "$f"; exit 0; }
  state_dirs && mkdir -p "$(dirname "$f")" && cp "$here/session-state.md" "$f" && echo "$f"; exit $?
fi
cd "$(git rev-parse --show-toplevel)" || exit 2
{
  echo "== resume${name:+: $name} =="
  echo "branch $(git rev-parse --abbrev-ref HEAD) at $(git log -1 --format='%h %s' 2>/dev/null | cut -c1-90)"
  if [ -f "$f" ]; then
    # headings with something filled in; the template's <placeholders> are skipped
    awk '/^# / { next } /^## / { h = $0; next } /^[ \t]*$/ || /^<[^>]*>?$/ || /^Keep this short/ { next } h != "" { print h; h = "" } { print }' "$f" | cut -c1-240 | head -n 40 | head -c 2600; echo
  else echo "no state file $f (scripts/resume.sh init${name:+ $name})"; fi
  ch="$(git status --porcelain 2>/dev/null)"
  echo "## Uncommitted files: $(printf '%s' "$ch" | grep -c .)"; printf '%s\n' "$ch" | sed '/^$/d' | cut -c1-120 | head -n 15
  if [ -z "$name" ]; then
    # shellcheck disable=SC2012
    rv="$(ls -t "$state"/specs/*/review.md 2>/dev/null | head -n 1)"
  else rv="$state/resume/$name.review.md"; [ -f "$rv" ] || rv=""; fi
  if [ -n "$rv" ]; then
    echo "## Findings of the last review ($rv)"; grep -m 1 '^Verdict:' "$rv"
    grep -E '\[(CRITICAL|HIGH|MEDIUM)\]' "$rv" | grep -vi 'waiver: W-' | cut -c1-200 | head -n 8
  fi
  if rd="$(review_current)" && [ -s "$rd/doubts.md" ]; then echo "## Doubts written down in the last review"; tr '\t' ' ' < "$rd/doubts.md" | cut -c1-160 | tail -n 6; fi
} | head -c 5900
echo
