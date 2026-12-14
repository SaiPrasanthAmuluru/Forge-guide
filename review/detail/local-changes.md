# Local changes (uncommitted work)

Read when the target is uncommitted work (`--local`).

**Local changes not committed yet** (staged, unstaged and new files) - the developer's work
in progress. Run `scripts/local-changes.sh` to see what is there, then
`scripts/diff-scope.sh --local`, `scripts/impact.sh HEAD` and `scripts/reuse-scan.sh HEAD`
(they include untracked files and change nothing). Read a changed file's diff with
`git diff HEAD -- <file>` and a new file directly. The header is
`Reviewed: local changes on <branch> @ <short sha> (uncommitted) | Pass: ... | Mode: ... |
Coverage: ...`. There is no earlier head, so skip the incremental rules below. Do not stage,
commit, stash or edit anything; the code stays exactly as the developer left it. A review of
work in progress is a check before committing, not a PR approval: the verdict still
follows the gate, and a fresh session is still what makes the pass independent.
