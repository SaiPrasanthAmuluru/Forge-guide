# Router

Open a file only when its line applies.

- Every task: `AGENTS.md` (four rules, hard limits, path). Lite path: nothing more.
- Full path: `memory/workflow.md`. For a refactor or an API also `skills/refactor.md`, `api-integration.md`.
- A written spec was asked for: `memory/workflow-spec.md`, which names its own files.
- Spec from a ticket or document: `skills/spec-builder.md`. No codebase map: `skills/build-context.md`.
- Before writing code in an area: its notes below, then `context/flow-brief.md` for what they lack.
- Who uses a symbol: `scripts/impact.sh --symbols <name>`. Always live, never from a note.
- Is there a helper for this: `scripts/reuse-scan.sh --need "<words>"`.
- Text search: `scripts/git-safe.sh grep -n <text> -- <path>` (counts first when long).
- Lessons for the stack: `scripts/playbook.sh suggest "<task>"`, then `show <ID>`.
- Review: `review/review-prompt.md` and `scripts/review-prep.sh`, nothing else first.
- Where was I: `scripts/resume.sh`. Before handoff: `scripts/final-check.sh --local`, `pre-pr.sh --local`.
