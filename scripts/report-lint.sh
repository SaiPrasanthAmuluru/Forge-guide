#!/usr/bin/env bash
# report-lint.sh - is a session report generic enough to share? It must say what kind of work and
# what kind of miss it was, never which code, file, ticket, commit or person.
#
# Usage: scripts/report-lint.sh <report.md | ->
# Fails on: code blocks and inline code, file names and paths, code identifiers (camelCase,
#   TwoHumps, snake_case, calls), ticket and PR numbers, commit hashes, links, e-mail addresses and
#   @names, matches of the personal deny list ($FORGE_DENY_FILE, default ~/.forge/deny.txt), and a
#   "Task", "Miss" or "Should have been caught by" cell, or a "### Task <n> - <label>" heading, whose
#   label is not in context/report-vocab.txt.
# Allowed: the toolkit's own file names, playbook ids that exist, and the "word" rows of the vocabulary.
# A plain name of a person or product cannot be recognised by shape: put those in the deny list.
# Exit: 0 generic, 1 something to reword, 2 cannot check. Read-only. Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
f="${1:-}"; [ -n "$f" ] || { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
if [ "$f" = - ]; then cat > "$TD/r"; else cat "$f" > "$TD/r" 2>/dev/null || { echo "report-lint: cannot read $f" >&2; exit 2; }; fi
vocab="$here/context/report-vocab.txt"; [ -f "$vocab" ] || { echo "report-lint: missing $vocab" >&2; exit 2; }
grep -v '^#' "$vocab" | sed 's/[[:space:]]*#.*$//' > "$TD/vocab"
: > "$TD/hits"
( cd "$here" && { git ls-files 2>/dev/null || find . -type f; } | sed 's#.*/##' ) | sort -u > "$TD/ownfiles"
grep -hoE '^### [A-Z]+-[0-9]+' "$here"/playbooks/*.md | sed 's/^### //' | sort -u > "$TD/ownids"
awk -F'\t' '$1 == "word" { print $2 }' "$TD/vocab" > "$TD/words"
# hit <kind> <regex> [file of allowed tokens]: every match on every line, minus the allowed ones
hit() {
  grep -noE "$2" "$TD/r" 2>/dev/null | while IFS=: read -r n tok; do
    t="$(printf '%s' "$tok" | sed 's/^[^A-Za-z0-9@#`_]*//; s/[^A-Za-z0-9`)_]*$//')"
    [ -n "${3:-}" ] && printf '%s\n' "${t##*/}" | grep -qxF -f "$3" && continue
    printf '%s\t%s\t%s\n' "$n" "$1" "$t"
  done >> "$TD/hits"
}
hit "code" '`[^`]*`?'
hit "link" 'https?://[^ )]+'
hit "e-mail or name" '[A-Za-z0-9._%+-]*@[A-Za-z][A-Za-z0-9.-]*'
hit "file" '[A-Za-z0-9_+/.-]*[A-Za-z0-9_+-]\.(swift|kt|java|mm?|h|tsx?|jsx?|py|go|rs|rb|cs|cpp|md|json|ya?ml|plist|xib|storyboard|sh|sql|html|css|pbxproj)([^A-Za-z0-9]|$)' "$TD/ownfiles" # forge-allow: file extensions
hit "path" '[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/[A-Za-z0-9_./-]+' "$TD/ownfiles"
hit "ticket or PR" '(^|[^A-Za-z0-9])(#[0-9]+|(PR|MR|issue|ticket|bug) #?[0-9]+)'
hit "ticket or PR" '[A-Z][A-Z0-9]+-[0-9]+' "$TD/ownids"
hit "identifier" '[a-z][a-z0-9]*([A-Z][A-Za-z0-9]*)+|[A-Z][a-z0-9]+([A-Z][a-z0-9]*)+' "$TD/words"
hit "identifier" '[A-Za-z0-9]+(_[A-Za-z0-9]+)+|[A-Za-z_][A-Za-z0-9_]*\([a-z_:]*\)'
# a hash has both a letter and a digit, so plain numbers and plain words pass
grep -noE '(^|[^A-Za-z0-9])[0-9a-f]{7,40}([^A-Za-z0-9]|$)' "$TD/r" | while IFS=: read -r n tok; do
  t="$(printf '%s' "$tok" | tr -cd '0-9a-f')"
  case "$t" in *[a-f]*) case "$t" in *[0-9]*) printf '%s\tcommit\t%s\n' "$n" "$t" ;; esac ;; esac
done >> "$TD/hits"
deny="${FORGE_DENY_FILE:-$HOME/.forge/deny.txt}"
if [ -f "$deny" ]; then
  grep -vE '^[[:space:]]*(#|$)' "$deny" > "$TD/deny"
  [ -s "$TD/deny" ] && grep -niEo -f "$TD/deny" "$TD/r" | while IFS=: read -r n tok; do printf '%s\tdeny list\t%s\n' "$n" "$tok"; done >> "$TD/hits"
else echo "note: no deny list at $deny, so names of people and products were not checked"; fi
# labels: table columns by header name, and task headings
awk -F'\t' -v out="$TD/hits" '
  function trim(s) { gsub(/^[ \t*]+|[ \t*]+$/, "", s); return s }
  function check(kind, v) { v = tolower(trim(v)); if (v == "" || v == "-" || v == "none" || v ~ /^none this session/) return
    if (!((kind SUBSEP v) in ok)) printf "%d\tnot in the vocabulary (%s)\t%s\n", FNR, kind, v >> out }
  NR == FNR { ok[$1 SUBSEP tolower($2)] = 1; next }
  /^### Task [0-9]+/ { h = $0; sub(/^### Task [0-9]+[ :-]*/, "", h); sub(/ - .*$/, "", h); check("task", h) }
  /^[ \t]*\|/ {
    n = split($0, c, "|")
    if (!intable) { intable = 1; delete col; for (i = 2; i < n; i++) { v = tolower(trim(c[i]))
        if (v == "task") col[i] = "task"; else if (v == "miss") col[i] = "miss"; else if (v == "should have been caught by") col[i] = "stage" }; next }
    if ($0 ~ /^[ \t]*\|[ \t:|-]+$/) next
    for (i in col) check(col[i], c[i]); next }
  { intable = 0 }
' "$TD/vocab" "$TD/r"
if [ -s "$TD/hits" ]; then
  sort -u "$TD/hits" | sort -t "$(printf '\t')" -k1,1n | awk -F'\t' '{ printf "line %s: %s: %s\n", $1, $2, $3 }'
  echo "report-lint: reword the lines above with the labels in context/report-vocab.txt, then run it again."; exit 1
fi
echo "report-lint: generic - no code, files, ids, commits, links or listed names."
exit 0
