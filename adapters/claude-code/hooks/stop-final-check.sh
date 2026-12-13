#!/usr/bin/env bash
# stop-final-check.sh - Claude Code Stop hook: do not let the agent finish while the uncommitted
# work has not passed scripts/final-check.sh --local in exactly its current state.
# A clean --local run writes the state's hash to <git dir>/forge/final-check.stamp; this compares.
# Lets the stop through when: not a git checkout, nothing uncommitted (only .forge/ state counts as
# nothing), the hook already blocked once this turn (stop_hook_active), or FORGE_STOP_GATE=off.
# Prints {"decision":"block","reason":...} to block. Needs only bash, grep and git.
set -u
[ "${FORGE_STOP_GATE:-on}" = off ] && exit 0
input="$(cat)"
printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
changed="$(git status --porcelain --untracked-files=normal 2>/dev/null | grep -Ev '^.. \.forge/' || true)"
[ -n "$changed" ] || exit 0
fc="${FORGE_HOME:-}/scripts/final-check.sh"; [ -x "$fc" ] || exit 0
now="$("$fc" --state-hash 2>/dev/null)"
stamp="$(cut -d" " -f1 "$(git rev-parse --git-dir)/forge/final-check.stamp" 2>/dev/null)"
[ -n "$now" ] && [ "$now" = "$stamp" ] && exit 0
reason="The uncommitted changes have not passed final-check in their current state. Run $fc --local, fix what it prints, and run it again until it says clean (a run where the spell check did not run counts: say so in the handoff). Then finish."
printf '{"decision":"block","reason":"%s"}\n' "$reason"
exit 0
