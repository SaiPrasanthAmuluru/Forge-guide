#!/usr/bin/env bash
# shortcuts.sh - list the deliberate simplifications left in the code, so they are a list and not a
# surprise. A shortcut is marked where it is taken, in any comment style:
#   shortcut: <what was left out> - redo when <condition>
# Usage (inside the project's git checkout):
#   scripts/shortcuts.sh            every marker in the tracked and new files, by file
#   scripts/shortcuts.sh <base>     only the ones added since <base> (for the handoff)
# A marker without "redo when" is flagged; exit 1 when there is one. Read-only. Bash 3.2 / BSD safe.
set -u
case "${1:-}" in -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
top="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "Run this inside the project's git checkout." >&2; exit 2; }
sdir="$(cd "$(dirname "$0")" && pwd)"; cd "$top" || exit 2
# shellcheck source=scripts/_excludes.sh
. "$sdir/_excludes.sh"
all="$(git grep -nIE --untracked '(//|#|/\*|<!--|--|;|\*)[[:space:]]*shortcut:[[:space:]]' -- . 2>/dev/null | grep -Ev "$VENDOR")"
if [ -n "${1:-}" ]; then
  git rev-parse -q --verify "$1^{commit}" >/dev/null || { echo "unknown revision $1" >&2; exit 2; }
  added="$(git diff -U0 --no-color "$1" -- . | grep '^+' | sed 's/^+//' | grep 'shortcut:')"
  new="$(git ls-files --others --exclude-standard)"
  all="$(printf '%s\n' "$all" | while IFS= read -r l; do [ -n "$l" ] || continue; r="${l#*:}"
    if printf '%s\n' "$added" | grep -qxF -e "${r#*:}" || printf '%s\n' "$new" | grep -qxF -e "${l%%:*}"; then printf '%s\n' "$l"; fi; done)"
fi
[ -n "$all" ] || { echo "no shortcut: markers${1:+ added since $1}"; exit 0; }
printf '%s\n' "$all" | cut -c1-220
bad="$(printf '%s\n' "$all" | grep -vc 'redo when')"
echo "$(printf '%s\n' "$all" | wc -l | tr -d ' ') shortcut(s), $bad without \"redo when\""
[ "$bad" -eq 0 ]
