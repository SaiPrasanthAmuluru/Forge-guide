#!/usr/bin/env bash
# context-pack.sh - the small context a task starts from: the router (which file answers what), the
# saved notes of the areas the task touches, and whether each note is still true.
#
# Usage (inside the project's git checkout):
#   scripts/context-pack.sh <path> [path ...]        the pack for those files or folders
#   scripts/context-pack.sh note <name> <path> ...   start a map note for a module: what it is, its
#                                                    entry points, owners of state, helpers
#   scripts/context-pack.sh flow <name> <path> ...   start a flow note: the finished flow map of
#                                                    context/flow-brief.md, for the next task there
#   scripts/context-pack.sh done <name>              the note was checked again: stamp it with the
#                                                    base's current commit
#   scripts/context-pack.sh list
# Notes live in <state>/map/<name>.md and <name>.flow.md: local, never in the project's git, one per
# module, 300-500 tokens, every row with a path. A row inferred rather than read ends with "?".
# A note is printed when a given path is inside a folder on its "covers:" line. It is STALE when a
# path it cites changed or a file was added or removed under its folders; re-read those rows only.
# Who calls a symbol, and any claim about current code, is always checked live, never from a note.
# Bash 3.2 / BSD safe. Writes only the notes.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
[ "$#" -ge 1 ] || { sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "Run this inside the project's git checkout." >&2; exit 2; }
# shellcheck source=scripts/_state.sh
. "$here/scripts/_state.sh"
map="$state/map"; top="$(git rev-parse --show-toplevel)"; prefix="$(git rev-parse --show-prefix)"
field() { sed -n "s/^$1: *//p" "$2" | head -n 1; }
base_ref() {
  for r in "$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" origin/main origin/master main master; do
    [ -n "$r" ] && git rev-parse -q --verify "$r^{commit}" >/dev/null && { echo "$r"; return; }; done
  git rev-parse --abbrev-ref HEAD
}
rel() { p="${1#"$top"/}"; [ "$p" = "$1" ] && p="$prefix$1"; p="${p#./}"; printf '%s\n' "${p%/}"; }
name_ok() { case "$1" in ''|*[!A-Za-z0-9._-]*|.*) echo "context-pack: a note name has letters, digits, '.', '_' or '-'" >&2; exit 2 ;; esac; }
case "$1" in
  note|flow)
    kind="$1"; name="${2:-}"; name_ok "$name"; [ "$#" -ge 3 ] || { echo "context-pack $kind: give the name and the folders it covers" >&2; exit 2; }
    shift 2; f="$map/$name.md"; [ "$kind" = flow ] && f="$map/$name.flow.md"
    [ ! -e "$f" ] || { echo "context-pack: $f exists; edit it, then run \"context-pack.sh done\"" >&2; exit 1; }
    state_dirs && mkdir -p "$map" || exit 1
    cov=""; for p in "$@"; do cov="$cov${cov:+, }$(rel "$p")"; done; b="$(base_ref)"
    { printf -- '---\nbase_ref: %s\nsnapshot_commit: %s\ncaptured_at: %s\ncovers: %s\n---\n\n' "$b" "$(git rev-parse "$b")" "$(date +%F)" "$cov"
      if [ "$kind" = flow ]; then printf '# Flow: %s\n\n- Entry points:\n- Flow, one line per hop with file:line:\n- Owner and source of truth of each state:\n- Boundaries (role, session, account):\n- Closest analogue, one file per layer:\n- Not traced:\n' "$name"
      else printf '# %s\n\n- Purpose:\n- Entry points (path):\n- Main types and what each owns (path):\n- Shared helpers to reuse (path):\n- Tests (path):\n- Traps:\n' "$name"; fi; } > "$f"
    echo "$f"; exit 0 ;;
  done)
    name="${2:-}"; name="${name%.md}"; name_ok "$name"; f="$map/$name.md"; [ -f "$f" ] || { echo "context-pack: no note $f" >&2; exit 1; }
    c="$(git rev-parse "$(field base_ref "$f")")" || exit 1; t="$(mktemp)"
    sed "s/^snapshot_commit:.*/snapshot_commit: $c/; s/^captured_at:.*/captured_at: $(date +%F)/" "$f" > "$t" && cat "$t" > "$f"; rm -f "$t"
    echo "$f checked at $(git rev-parse --short "$c")"; exit 0 ;;
  list)
    for f in "$map"/*.md; do [ -f "$f" ] && echo "$(basename "$f" .md): $(field covers "$f")"; done; exit 0 ;;
  -*) echo "unknown option $1" >&2; exit 2 ;;
esac

cat "$here/context/router.md"
echo; echo "## Codebase map"
snap="$state/context/base-snapshot.md"; [ -f "$snap" ] || snap="$here/context/base-snapshot.md"
echo "$snap: $("$here/scripts/check-context-freshness.sh" "$snap" 2>&1 | head -n 1)"
echo; echo "## Area notes"
left=""; shown=""
for a in "$@"; do
  p="$(rel "$a")"; hit=0
  for f in "$map"/*.md; do
    [ -f "$f" ] || continue
    cov=(); while IFS= read -r c; do [ -n "$c" ] && cov+=("$c"); done <<< "$(field covers "$f" | awk '{ gsub(/, /, "\n"); print }')"
    for c in ${cov[@]+"${cov[@]}"}; do
      [ "$p" = . ] || case "$p/" in "$c"/*) ;; *) case "$c/" in "$p"/*) ;; *) continue ;; esac ;; esac
      hit=1; case "$shown" in *"|$f|"*) break ;; esac; shown="$shown|$f|"
      echo; echo "### $(basename "$f" .md)"
      "$here/scripts/check-context-freshness.sh" "$f" 2>&1 | grep -v '^Next:'
      b="$(field base_ref "$f")"; s="$(field snapshot_commit "$f")"
      ad="$(git -C "$top" diff --name-status --diff-filter=ADR "$s" "$b" -- "${cov[@]}" 2>/dev/null | head -n 8)"
      [ -z "$ad" ] || { echo "[STALE] files added, removed or moved here since the note:"; printf '%s\n' "$ad" | sed 's/^/  /'; }
      n="$(wc -c < "$f" | tr -d ' ')"; [ "$n" -le 2000 ] || echo "(note is $n bytes, over the 500-token size: cut rows)"
      awk 'NR == 1 && $0 == "---" { h = 1; next } h && $0 == "---" { h = 0; next } !h' "$f" | sed '/^$/d' | head -c 2000; echo
      break
    done
  done
  [ "$hit" = 1 ] || left="$left $p"
done
[ -z "$left" ] || { echo; echo "No note covers:$left"; echo "After mapping the area, save it: scripts/context-pack.sh flow <name> <folder>"; }
