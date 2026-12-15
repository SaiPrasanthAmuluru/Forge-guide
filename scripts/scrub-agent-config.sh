#!/usr/bin/env bash
# scrub-agent-config.sh - remove agent instruction and config files from a THROWAWAY checkout
# before an agent reviews it, so a pull request cannot steer the reviewer with its own
# CLAUDE.md, AGENTS.md, settings, hooks, skills or MCP servers.
#
# Usage: scripts/scrub-agent-config.sh --yes [--keep <relpath>]... <dir>
# Removes, at any depth under <dir>: CLAUDE.md, CLAUDE.local.md, AGENTS.md, .claude/, .mcp.json,
# .cursor/, .cursorrules. Never enters .git, never touches a --keep path (e.g. the toolkit folder  # forge-allow: the files it removes
# when it sits inside the checkout). The review still sees changes to these files through git
# (diffs come from commits, not the working tree). Deletes files: --yes is required, and it is
# meant for CI checkouts and temporary worktrees only, never your own working copy.
# Exit 0 after scrubbing (lists what it removed), 2 on usage errors. Bash 3.2 / BSD safe.
set -u
yes=0; dir=""; keep=""
while [ $# -gt 0 ]; do
  case "$1" in
    --yes) yes=1 ;;
    --keep) shift; keep="$keep ${1:-}" ;;
    -*) echo "scrub-agent-config: unknown option $1" >&2; exit 2 ;;
    *) dir="$1" ;;
  esac; shift
done
[ -n "$dir" ] && [ -d "$dir" ] || { echo "scrub-agent-config: give an existing directory" >&2; exit 2; }
[ "$yes" = 1 ] || { echo "scrub-agent-config: refusing without --yes (it deletes files; use only on a throwaway checkout)" >&2; exit 2; }
cd "$dir" || exit 2

prune="-name .git"
for k in $keep; do k="${k#./}"; k="${k%/}"; prune="$prune -o -path ./$k"; done
dirs='-name .claude -o -name .cursor'   # forge-allow: the agent config folders it removes
files='-name CLAUDE.md -o -name CLAUDE.local.md -o -name AGENTS.md -o -name .mcp.json -o -name .cursorrules'  # forge-allow
# shellcheck disable=SC2086
# NUL-delimited: a newline is legal in a file name, so a PR could otherwise smuggle in a second,
# absolute "path". Only paths under the checkout (./...) are ever removed.
n=0
while IFS= read -r -d '' p; do
  case "$p" in ./*) ;; *) continue ;; esac
  case "/$p/" in */../*) continue ;; esac
  rm -rf -- "$p" && { echo "removed $p"; n=$((n + 1)); }
done < <(find . \( $prune \) -prune -o \( $dirs \) -print0 -prune -o \( $files \) -print0)
echo "scrub-agent-config: removed $n agent config path(s) from $dir"
