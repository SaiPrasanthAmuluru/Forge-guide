#!/usr/bin/env bash
# session-start.sh - Claude Code SessionStart hook. After a compaction (source "compact") or a
# resume, the rules loaded at the start may be summarised away; print a short reminder that the
# session adds to the agent's context. Silent on a fresh start. Needs only bash and grep.
set -u
input="$(cat)"
printf '%s' "$input" | grep -Eq '"source"[[:space:]]*:[[:space:]]*"(compact|resume)"' || exit 0
fh="${FORGE_HOME:-}"
cat <<MSG
Forge-guide reminder (context was compacted or resumed):
- ${fh:-\$FORGE_HOME}/AGENTS.md still applies: the four rules and the path. A lite task needs
  only final-check; a full-path task follows ${fh:-\$FORGE_HOME}/memory/workflow.md (list the
  places, short plan, write, check each place, final-check, independent review).
- Where the task stands is printed below; keep .forge/session-state.md current. Re-read a file
  before editing it rather than trusting the summary.
- Before finishing: ${fh:-\$FORGE_HOME}/scripts/final-check.sh --local must be clean for the current state.
- Never commit, push or open a PR unless the developer asked for that exact action.
MSG
[ -n "$fh" ] && [ -x "$fh/scripts/resume.sh" ] && { echo; "$fh/scripts/resume.sh" 2>/dev/null; }
exit 0
