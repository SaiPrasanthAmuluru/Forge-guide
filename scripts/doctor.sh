#!/usr/bin/env bash
# doctor.sh - check the setup Forge's scripts need and list EVERY problem at once, with the fix.
#
# Usage: scripts/doctor.sh [--offline]
#   --offline  skip the one network call (the git host API check)
# Checks: required tools (git, jq, curl, python3, awk), optional ones (gh, az, codespell and
# the shell linter), FORGE_HOME, that the current folder is a git checkout with an origin, and one cheap
# read-only API call to the origin's host (GitHub: gh api rate_limit; Azure DevOps: the repository,
# with the token pr-threads.sh uses). An Azure 401/403 often means the VPN is off or the token
# expired. With Claude Code settings on this machine it also names the git deny rules that are missing. # forge-allow
# Exit 0 when nothing required is missing, 1 otherwise. Read-only. Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
offline=0; [ "${1:-}" = "--offline" ] && offline=1
problems=0; warns=0
bad()  { echo "  PROBLEM  $1"; echo "           fix: $2"; problems=$((problems + 1)); }
warn() { echo "  note     $1"; warns=$((warns + 1)); }
ok()   { echo "  ok       $1"; }

echo "== forge doctor =="
for t in git jq curl python3 awk; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t"; else bad "$t is not installed" "install $t (scripts that read PRs, findings JSON or APIs need it)"; fi
done
if command -v git >/dev/null 2>&1; then
  gerr="$(git --version 2>&1)" || bad "git does not run: $gerr" "put a working git first on PATH"
fi
use_of() { case "$1" in gh) echo "GitHub PRs" ;; az) echo "Azure DevOps PR lookups" ;; codespell) echo "final-check spelling" ;; *) echo "script lint" ;; esac; }
for t in gh az codespell shellcheck; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t (optional)"; else warn "$t not installed (optional: $(use_of "$t"))"; fi
done

fh="${FORGE_HOME:-}"
if [ -z "$fh" ]; then bad "FORGE_HOME is not set" "export FORGE_HOME=$here (in your shell profile)"
elif [ ! -f "$fh/AGENTS.md" ] || [ ! -x "$fh/scripts/review-prep.sh" ]; then bad "FORGE_HOME=$fh is not the toolkit" "export FORGE_HOME=$here"
else ok "FORGE_HOME=$fh"; fi

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  url="$(git remote get-url origin 2>/dev/null || true)"
  if [ -z "$url" ]; then warn "no origin remote: PR scripts need one"
  else
    ok "git checkout, origin set"
    if [ "$offline" = 1 ]; then warn "API check skipped (--offline)"
    else
      case "$url" in
        *dev.azure.com*|*visualstudio.com*)
          # shellcheck source=scripts/_ado.sh
          . "$here/scripts/_ado.sh"
          ident="$(FORGE_THREADS_PARSE_ONLY=1 "$here/scripts/pr-threads.sh" 1 2>/dev/null)"
          if ! ado_token; then bad "no Azure DevOps token" "set FORGE_AZURE_PAT or save the Keychain item forge-azure-pat (see scripts/pr-threads.sh)"
          elif [ -z "$ident" ]; then bad "origin is not a readable Azure DevOps URL: $url" "check git remote get-url origin"
          else
            ado_urls "$ident"
            code="$(ado_curl -o /dev/null -w '%{http_code}' --max-time 20 "$ado_repo?api-version=7.1" 2>/dev/null)"
            case "$code" in
              200) ok "Azure DevOps API reachable, token accepted" ;;
              401|403) bad "Azure DevOps answered $code" "turn the VPN on if the organisation needs it, then check the token's expiry and Code (Read) scope" ;;
              000|"") bad "Azure DevOps not reachable" "check the network or VPN" ;;
              *) bad "Azure DevOps answered $code" "check the origin URL and the token" ;;
            esac
          fi ;;
        *github.com*)
          if ! command -v gh >/dev/null 2>&1; then bad "origin is GitHub but gh is not installed" "install gh and run gh auth login"
          elif gh api rate_limit --jq .rate.remaining >/dev/null 2>&1; then ok "GitHub API reachable, gh signed in"
          else bad "gh cannot reach the GitHub API" "run gh auth status, then gh auth login"; fi ;;
        *) warn "origin host not recognised ($url): PR scripts support GitHub and Azure DevOps" ;;
      esac
    fi
  fi
else warn "not inside a git checkout: run this from a project to check its remote"; fi

# An agent's own settings: the deny rules that stop it switching branches or committing unasked
cs="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"  # forge-allow
if [ -f "$cs/settings.json" ] && command -v python3 >/dev/null 2>&1; then
  no="$(python3 -I - "$here/adapters/claude-code/settings.json" "$cs/settings.json" .claude/settings.json .claude/settings.local.json <<'PY'
import json, sys
def deny(f):
    try: return set(json.load(open(f)).get("permissions", {}).get("deny", []))
    except (OSError, ValueError, AttributeError): return set()
have = set().union(*map(deny, sys.argv[2:]))
print(", ".join(sorted(r for r in deny(sys.argv[1]) if r not in have and r.replace(":*", " *") not in have)))
PY
)"
  if [ -n "$no" ]; then warn "missing deny rule(s) in $cs/settings.json: $no (copy \"deny\" from adapters/claude-code/settings.json)"  # forge-allow
  else ok "git deny rules"; fi
fi

echo
if [ "$problems" -gt 0 ]; then echo "doctor: $problems problem(s), $warns note(s). Fix the problems above, then run it again."; exit 1; fi
echo "doctor: ready ($warns note(s))."
