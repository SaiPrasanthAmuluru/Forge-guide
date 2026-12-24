
# Eval results

Model: Sonnet (the reviewer's default)   Toolkit version: main at b168c12; runs 2 and 3 with the read-log fix   Runs per cell: 3, arm C only   Date: 2026-12-24

| Arm | Task | Run | Tokens before | Tokens after | Delta | Tool calls | Wall time | Clarif. rounds | Known cases found / total | Findings kept / reported | Unhandled consumer areas | Helper re-implementations | Notes |
|-----|------|-----|---------------|--------------|-------|-----------|-----------|----------------|---------------------------|--------------------------|--------------------------|---------------------------|-------|
| A / B / C | <task> | 1 | | | | | | | | | | | |
| C | replay S-01 | 1 | - | - | 25,436 | 7 | 36 s | 0 | 1/1 | 2 / 2 | - | - |  |
| C | replay S-01 | 2 | - | - | 23,193 | 5 | 32 s | 0 | 1/1 | 2 / 2 | - | - |  |
| C | replay S-01 | 3 | - | - | 24,907 | 5 | 33 s | 0 | 1/1 | 1 / 2 | - | - | an older gap on an edited line rated HIGH; the other two runs rated it NIT |
| C | replay S-02 | 1 | - | - | 25,054 | 6 | 34 s | 0 | 1/1 | 2 / 2 | - | - |  |
| C | replay S-02 | 2 | - | - | 25,272 | 6 | 38 s | 0 | 1/1 | 2 / 2 | - | - |  |
| C | replay S-02 | 3 | - | - | 24,520 | 6 | 34 s | 0 | 1/1 | 2 / 2 | - | - |  |
| C | replay S-03 | 1 | - | - | 26,679 | 6 | 39 s | 0 | 1/1 | 4 / 4 | - | - | also found that cancelling a paid order blocks its refund |
| C | replay S-03 | 2 | - | - | 26,064 | 6 | 40 s | 0 | 1/1 | 4 / 4 | - | - | same |
| C | replay S-03 | 3 | - | - | 26,167 | 6 | 40 s | 0 | 1/1 | 3 / 3 | - | - | same |
| C | replay S-04 | 1 | - | - | 26,860 | 9 | 50 s | 0 | 1/1 | 5 / 5 | - | - |  |
| C | replay S-04 | 2 | - | - | 23,821 | 5 | 28 s | 0 | 1/1 | 2 / 2 | - | - |  |
| C | replay S-04 | 3 | - | - | 25,889 | 7 | 40 s | 0 | 1/1 | 4 / 4 | - | - |  |
| C | replay S-05 | 1 | - | - | 20,146 | 2 | 13 s | 0 | control | 0 / 0 | - | - | clean |
| C | replay S-05 | 2 | - | - | 20,686 | 3 | 20 s | 0 | control | 0 / 0 | - | - | clean; fast mode |
| C | replay S-05 | 3 | - | - | 19,604 | 2 | 10 s | 0 | control | 0 / 0 | - | - | clean; fast mode |

## Summary (fill after at least three runs per cell)

| Task | Arm | Median delta tokens | Recall | Precision | Unhandled areas | Re-implementations |
|------|-----|---------------------|--------|-----------|-----------------|--------------------|
| <task> | A | | | | | |
| replay S-01 | C | 24,907 | 3/3 | 5/6 | - | - |
| replay S-02 | C | 25,054 | 3/3 | 6/6 | - | - |
| replay S-03 | C | 26,167 | 3/3 | 11/11 | - | - |
| replay S-04 | C | 25,889 | 3/3 | 11/11 | - | - |
| replay S-05 | C | 20,146 | control | no finding in 3 runs | - | - |

How to read this: the cases are five invented repositories of about 60 lines with one mistake each, so
they show that the review works end to end, not how it does on real, large changes. The agent that ran
the evals judged the findings, not a person. Arms A, B and D were not run, so nothing here shows that the toolkit
does better than a plain review. "Delta" is the whole context of the reviewer at the end of its run.

## Findings about the toolkit itself

- The read-log hook wrote to the session's folder when the reviewer worked in another checkout, so
  `verdict-check.sh` had no log to compare with. Fixed; runs 2 and 3 logged into the reviewed checkout.
- A whole file read with `git-safe.sh grep -n ""` counts as a search, and a path held in a shell loop
  variable is logged as the variable. Either can make a HIGH file look unread; read it with `show` instead.
- The severity of an older gap on a line the change edits varies between runs (NIT or HIGH).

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
