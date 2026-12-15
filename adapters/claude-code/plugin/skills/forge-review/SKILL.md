---
name: forge-review
description: "Use when asked to review a pull request, a commit range, unpushed commits or uncommitted local changes."
---

This is a thin wrapper. The review rubric lives in one place, the toolkit files below.

1. Read `$FORGE_HOME/memory/workflow.md` ("Reviewing a diff") if it has not been read in this session.
2. Prefer the read-only `forge-reviewer` subagent, so the review runs in a fresh context and
   counts as the independent pass: `forge-reviewer: review <base>..<head>` (or the PR number).
3. Doing it here instead: run `$FORGE_HOME/scripts/review-prep.sh <PR | base..head | --local> --diff`
   once, then follow `$FORGE_HOME/review/review-prompt.md`. Read diffs only through
   `$FORGE_HOME/scripts/git-safe.sh`. A review in this context is an author pass, not independent.
4. Check the finished review with `$FORGE_HOME/scripts/verdict-check.sh <review.md>`.

Never edit, stage, commit, push or post anything during a review; it reports.
If `FORGE_HOME` is not set, ask the developer where the Forge-guide toolkit is kept. Do not guess.
