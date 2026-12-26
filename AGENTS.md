# AGENTS.md

Mode: strict

Single entry point for any agent (the open `AGENTS.md` convention; `CLAUDE.md` only imports it).
This file is loaded in every session, so it holds only the rules that always apply and a router.
Everything else is read when a step names it. Plain questions and chat need nothing more.

## Four rules (every task)

1. **Think before coding.** State your assumptions. If a request has two readings, name them
   and ask; never pick one silently. If a simpler approach exists, say so.
2. **Simplicity first.** Minimum code that solves the task: no unrequested feature, option or
   abstraction, no handling for states that cannot occur.
3. **Surgical changes.** Every changed line traces to the request. Match the code as it is;
   no drive-by refactor, rename or reformat; remove only what your own change orphaned.
4. **Goal-driven.** Turn the task into checks ("reproduce the bug in a test, then make it
   pass"); write each plan step as `<step> -> verify: <check>` and loop until the checks pass.

## Hard limits

- Never commit, stage, push, branch or open a PR unless the developer asked for that exact
  action; do not ask whether to. Say the work is ready and stop.
- Code stays local: no third-party services for source or diffs; install or connect nothing unasked.
- Don't run builds or test suites unless asked; say what to run. The read-only toolkit scripts are fine.
- One session per pull request; changes to this toolkit get a session of their own.
- Say what was read, what was not, and what is assumed; never claim "done" before the checks ran.

## Pick the path

- **Lite** - one or two files, about 30 changed lines or fewer, no path in
  `context/risk-paths.txt`, no shared contract, API or dependency change. Steps: the four rules,
  the edit, `scripts/final-check.sh --local` until clean, a self-check of the diff against the
  four rules, a short handoff. No spec, map or independent pass. If `scripts/diff-scope.sh
  --local` then suggests a mode above `fast`, or the change grew, switch to the full path.
- **Full** - everything else (features, risky fixes, refactors, API integrations): read
  `memory/workflow.md` and follow it (understand, agree on a short plan, write, check,
  independent review). When the developer asks for a written spec, or the work will span
  sessions, follow `memory/workflow-spec.md` instead.
- **Review** - a PR, range or local changes: `review/review-prompt.md`, in a fresh context
  where one exists (a read-only reviewer subagent or another session).
- **Toolkit changes** - also read `memory/maintenance.md`.

## Where state lives

When the toolkit is the project, `specs/`, `logs/` and `session-state.md`
sit beside this file; when it is kept outside the project, they live in the project under
`.forge/`. Templates, playbooks, scripts and skills are always read from the toolkit. Paths in these files
are relative to the toolkit root; when it is kept outside the project, `FORGE_HOME` names it
(`export FORGE_HOME=~/Apps/Forge-guide`) and scripts are run by absolute path.
