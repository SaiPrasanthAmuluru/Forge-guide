#!/usr/bin/env bash
# command-gate.sh - Claude Code PreToolUse hook for Bash: commands that publish or build need the
# developer's explicit approval each time. It answers "ask", so Claude Code shows the permission
# prompt even when an allow rule would let the command through.
# Gated by default: git commit, push, checkout, switch, stash, reset, and xcodebuild. settings.json also
# denies the git ones; this catches the forms a deny rule misses, such as git -C <folder> switch. Replace the list with FORGE_GATED_COMMANDS
# (an extended regex matched against the command text); FORGE_GATE=off turns the hook off.
# Needs only bash and grep.
set -u
[ "${FORGE_GATE:-on}" = off ] && exit 0
input="$(cat)"
cmd="$(printf '%s' "$input" | tr '\n' ' ' | sed -nE 's/.*"command"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p')"
[ -n "$cmd" ] || exit 0
# A gated word may follow a separator or a quote (sh -c "git push", bash -c 'git commit').
re="${FORGE_GATED_COMMANDS:-(^|[;&|(\`[:space:]\"'\\])(git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+(commit|push|checkout|switch|stash|reset)|xcodebuild)([[:space:];&|)\"'\\]|$)}"
printf '%s' "$cmd" | grep -Eq "$re" || exit 0
what="$(printf '%s' "$cmd" | grep -Eo "$re" | head -n 1 | sed -E "s/^[;&|(\`[:space:]\"'\\\\]+//; s/[;&|)\"'\\\\[:space:]]+\$//")"
printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"Forge gate: %s needs your explicit approval (commits, pushes, branch switches, stashes, resets and builds are your call)."}}\n' "$(printf '%s' "$what" | tr -d '"\\')"
exit 0
