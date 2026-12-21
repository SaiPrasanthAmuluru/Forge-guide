# Router

Open a file only when its line applies.

- Every task: `AGENTS.md` (four rules, hard limits, path). Lite path: nothing more.
- Full path: `memory/workflow.md`, then `memory/constitution.md` and `memory/quality-gate.md` once.
- One skill per task: `skills/new-feature.md`, `bug-fix.md`, `refactor.md`, `api-integration.md`.
- Spec from a ticket or document: `skills/spec-builder.md`. No codebase map: `skills/build-context.md`.
- Before writing code in an area: its notes below, then `context/flow-brief.md` for what they lack.
- Who uses a symbol: `scripts/impact.sh --symbols <name>`. Always live, never from a note.
- Is there a helper for this: `scripts/reuse-scan.sh --need "<words>"`.
- Text search: `scripts/git-safe.sh grep -n <text> -- <path>` (counts first when long).
- Lessons for the stack: `scripts/playbook.sh suggest "<task>"`, then `show <ID>`.
- Review: `review/review-prompt.md` and `scripts/review-prep.sh`, nothing else first.
- Where was I: `scripts/resume.sh`. Before handoff: `scripts/final-check.sh --local`.
