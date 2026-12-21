
# Eval results

Model: <name/version>   Toolkit version: <v>   Runs per cell: <n>   Date range: <from - to>

| Arm | Task | Run | Tokens before | Tokens after | Delta | Tool calls | Wall time | Clarif. rounds | Known cases found / total | Findings kept / reported | Unhandled consumer areas | Helper re-implementations | Notes |
|-----|------|-----|---------------|--------------|-------|-----------|-----------|----------------|---------------------------|--------------------------|--------------------------|---------------------------|-------|
| A / B / C | <task> | 1 | | | | | | | | | | | |
| C | replay S-01 | not run yet | | | | | | | | | | | |
| C | replay S-02 | not run yet | | | | | | | | | | | |
| C | replay S-03 | not run yet | | | | | | | | | | | |
| C | replay S-04 | not run yet | | | | | | | | | | | |
| C | replay S-05 | not run yet | | | | | | | | | | | |

## Summary (fill after at least three runs per cell)

| Task | Arm | Median delta tokens | Recall | Precision | Unhandled areas | Re-implementations |
|------|-----|---------------------|--------|-----------|-----------------|--------------------|
| <task> | A | | | | | |
| <task> | C | | | | | |

## Findings about the toolkit itself

- <what the numbers say to add, change or remove; link the case in review/regressions.md>

## Static load per path (measured, not estimated from runs)

What an agent reads before any project file, from `scripts/token-budget.sh --base <rev>`
(tokens about bytes / 4). Re-run it after any change to a core file.

| Path | Before (2026-12-13, aa91c68) | After (2026-12-14) | Change |
|---|---|---|---|
| Every session, chat included (`AGENTS.md`) | 2,675 | 723 | -73% |
| Lite task (new path) | 2,675 + full path | 723 | lite skips the full path |
| Full generation (worst case: workflow, constitution, gate, flow brief, one skill) | 9,997 | 10,355 | +4%: the four rules, simplicity and reproduce-first |
| Review: rules the reviewer loads (prompt, plus constitution and gate before) | 11,872 | 2,879 | -76% |
| Review worst case (re-review, threads, design questions, full template) | 11,872 | 4,313 + agent | -60% |

Review time: `review-prep.sh --diff` prints the READ files' diffs in the prep report, so a
review needs one prep call plus targeted confirmations instead of one diff read per batch, and
findings below HIGH are one line. Wall time per review is not measured yet; record it in the
table above with the A/B protocol in `evals/README.md`.
