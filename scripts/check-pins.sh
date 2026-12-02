#!/usr/bin/env bash
# check-pins.sh - every release pin of Forge-guide in this repo must name a tag that exists.
#
# Usage: scripts/check-pins.sh [repo-dir]      (default: this toolkit's root)
# Checks tracked files (git grep; stage a new file to include it) for Forge-guide's own pins:
#   Forge-guide/...@vX.Y.Z   ref: vX.Y.Z   --branch vX.Y.Z (or =)   default: vX.Y.Z
# quoted or not, with any pre-release suffix (v0.1.5-rc1), and that the agent plugin
# manifest's "version" has a matching vX.Y.Z tag. `ref:` and `default:` are not tied to
# Forge-guide, so another repo's pin in those forms is checked too. A line marked
# 'forge-allow' (a deliberate test fixture) is skipped.
# Tags come from `git ls-remote --tags origin`, so a tag that exists only in this clone does not
# count. If origin cannot be reached it falls back to local tags with a warning, or fails when
# CI or FORGE_PINS_STRICT=1 is set (CI checkouts carry tags, so a fallback there proves nothing).
# Exit 0 when every pin exists, 1 when one does not, 2 on usage errors or an unreachable origin
# in strict mode. Bash 3.2 / BSD safe.
set -u
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$root" 2>/dev/null || { echo "check-pins: no such directory: $root" >&2; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "check-pins: not a git repository: $root" >&2; exit 2; }

if remote="$(git ls-remote --tags origin 2>/dev/null)"; then
  tags="$(printf '%s\n' "$remote" | sed -n 's#.*refs/tags/\([^^]*\).*#\1#p' | sort -u)"
  src="origin"
elif [ -n "${CI:-}" ] || [ "${FORGE_PINS_STRICT:-0}" = 1 ]; then
  echo "check-pins: cannot list tags on origin; refusing to fall back to local tags (CI/strict)." >&2
  exit 2
else
  echo "check-pins: WARNING origin not reachable - checking against local tags, which may include unpushed ones."
  tags="$(git tag -l)"
  src="local tags"
fi

ver='v[0-9]+\.[0-9]+\.[0-9]+[-A-Za-z0-9.]*'
pat="(Forge-guide/[^@[:space:]]*@|ref:[[:space:]]+[\"']?|--branch[=[:space:]]+[\"']?|default:[[:space:]]+[\"']?)$ver"
list=""   # one "location<TAB>tag" per pin
while IFS= read -r line; do
  [ -n "$line" ] || continue
  loc="$(printf '%s' "$line" | cut -d: -f1,2)"
  for m in $(printf '%s' "${line#*:*:}" | grep -oE "$pat" | grep -oE "$ver\$" | sed 's/\.*$//'); do
    list="$list$loc	$m
"
  done
done <<EOF
$(git grep -nIE "$pat" -- . ':!scripts/check-pins.sh' 2>/dev/null | grep -v 'forge-allow')
EOF
plugin="adapters/claude-code/plugin/.claude-plugin/plugin.json"
if [ -f "$plugin" ]; then
  pv="$(sed -n 's/.*"version":[[:space:]]*"\([0-9][0-9A-Za-z.-]*\)".*/\1/p' "$plugin" | head -1)"
  [ -n "$pv" ] && list="$list$plugin:version	v$pv
"
fi

bad=0; n=0
while IFS='	' read -r loc tag; do
  [ -n "$tag" ] || continue
  n=$((n + 1))
  printf '%s\n' "$tags" | grep -qxF -- "$tag" || { echo "MISSING TAG $tag: $loc"; bad=1; }
done <<EOF
$list
EOF

newest="$(printf '%s\n' "$tags" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -t. -k1,1 -k2,2n -k3,3n | tail -1)"
echo "check-pins: $n pins checked against $src; newest tag ${newest:-none}"
[ "$bad" = 0 ] || { echo "check-pins: FAILED - create and push the tag first, or move the pin to an existing tag."; exit 1; }
