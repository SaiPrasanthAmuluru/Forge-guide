# shellcheck shell=bash disable=SC2034
# _state.sh - sourced by the log scripts. Sets $state to where project logs live:
# $FORGE_STATE if set; the toolkit itself when the toolkit IS the project; else <project>/.forge.
here="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
proj="${FORGE_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
if [ -n "${FORGE_STATE:-}" ]; then state="$FORGE_STATE"
elif [ "$proj" = "$here" ]; then state="$here"
else state="$proj/.forge"; fi
# Create $state/logs before writing to it. When that is <project>/.forge, keep it out of the project's
# git through .git/info/exclude (local, never committed), unless the project already tracks it.
state_dirs() {
  mkdir -p "$state/logs" || return 1
  [ "$state" = "$proj/.forge" ] || return 0
  sx_="$(cd "$proj" 2>/dev/null && git rev-parse --git-path info/exclude 2>/dev/null)" || return 0
  [ -n "$sx_" ] || return 0
  case "$sx_" in /*) ;; *) sx_="$proj/$sx_" ;; esac
  grep -qxE '/?\.forge/?' "$sx_" 2>/dev/null && return 0
  [ -z "$(git -C "$proj" ls-files -- .forge 2>/dev/null | head -n 1)" ] || return 0
  mkdir -p "$(dirname "$sx_")" 2>/dev/null
  # a file without a final newline must not have its last pattern joined to ours
  if [ -s "$sx_" ] && [ -n "$(tail -c 1 "$sx_")" ]; then echo >> "$sx_"; fi
  echo '.forge/' >> "$sx_" 2>/dev/null || true
}
# clean a free-text field so it cannot break a Markdown table row
clean() { printf '%s' "$1" | tr '|\n' '/ '; }
