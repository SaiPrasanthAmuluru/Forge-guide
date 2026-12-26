#!/usr/bin/env bash
# stop-final-check.sh - Claude Code Stop hook: do not let the agent finish while the uncommitted
# work has not passed scripts/final-check.sh --local in exactly its current state.
# A clean --local run writes the state's hash to <git dir>/forge/final-check.stamp; this compares.
# Lets the stop through when: not a git checkout, nothing uncommitted (only .forge/ state counts as
# nothing), the hook already blocked once this turn (stop_hook_active), or FORGE_STOP_GATE=off.
# It also blocks a session that ran review-prep.sh and logged no review row since (tool-log.sh notes
# the first, ledger-append.sh the second), so no review is missing from the ledger.
# Prints {"decision":"block","reason":...} to block. Needs only bash, grep and git.
set -u
[ "${FORGE_STOP_GATE:-on}" = off ] && exit 0
input="$(cat)"
printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
fh="${FORGE_HOME:-}"; row=""
sid="$(printf '%s' "$input" | sed -nE 's/.*"session_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9-]+)".*/\1/p' | cut -c1-36)"
if [ -n "$sid" ] && [ -f "$fh/scripts/_review_state.sh" ]; then
  # shellcheck source=scripts/_state.sh
  . "$fh/scripts/_state.sh"
  # shellcheck source=scripts/_review_state.sh
  . "$fh/scripts/_review_state.sh"
  began="$(awk -F'\t' -v s="$sid" '$3 == "review" && ($2 == s || index($2, s ".") == 1) { t = $1 } END { print t + 0 }' "$(review_root)/files-read" 2>/dev/null)"
  done_="$(cat "$(review_root)/logged" 2>/dev/null)"
  [ "${began:-0}" -gt "${done_:-0}" ] && row="This session's review has no row in the ledger. Add it: $fh/scripts/ledger-append.sh \\\"<what was reviewed>\\\" review <mode> - 0 0 \\\"<playbook ids or ->\\\" \\\"<verdict and findings>\\\" (the tokens are measured, never typed). "
fi
finish() { [ -z "$row" ] || printf '{"decision":"block","reason":"%s"}\n' "$row"; exit 0; }
changed="$(git status --porcelain --untracked-files=normal 2>/dev/null | grep -Ev '^.. \.forge/' || true)"
[ -n "$changed" ] || finish
fc="${FORGE_HOME:-}/scripts/final-check.sh"; [ -x "$fc" ] || finish
now="$("$fc" --state-hash 2>/dev/null)"
stamp="$(cut -d" " -f1 "$(git rev-parse --git-dir)/forge/final-check.stamp" 2>/dev/null)"
[ -n "$now" ] && [ "$now" = "$stamp" ] && finish
reason="${row}The uncommitted changes have not passed final-check in their current state. Run $fc --local, fix what it prints, and run it again until it says clean (a run where the spell check did not run counts: say so in the handoff). Then finish."
printf '{"decision":"block","reason":"%s"}\n' "$reason"
exit 0
