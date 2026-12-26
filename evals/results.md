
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
the evals judged the findings, not a person. The next section compares the prompt with two small ones. "Delta" is the whole context of the reviewer at the end of its run.

## Our prompt against two small ones (2026-12-24)

32 runs, all Sonnet, each in its own checkout, in the same read-only agent without the global rules. The short prompt is
arm D of `README.md` (474 bytes). The lean prompt is the public `ponytail-review` skill (5,147 bytes).
H-01 and H-02 hold 11 planted mistakes together: 10 bugs and one weakened test. "Own tokens" is the
context at the end minus 33,480, the size of the same agent doing nothing.

| H-01 and H-02, 3 runs each | Ours | Short | Lean |
|---|---|---|---|
| Bugs found | 30/30 | 30/30 | 30/30 |
| Weakened test found | 3/3 | 0/3 as a finding, 2/3 as a remark | 3/3 |
| Own tokens, mean | 21,900 | 10,900 | 13,800 |
| Wall time, mean | 41 s | 20 s | 26 s |
| Bugs whose severity changed between runs | 3 of 10 | 2 of 10 | 0 of 10, but it has three levels, not five |

| Easy cases | Ours (earlier runs, above) | Short | Lean |
|---|---|---|---|
| S-01, a flag nobody reads | 3/3 | 0/3: seen, then approved | 3/3 |
| S-02, S-03, S-04 | 9/9 | 3/3 (one run each) | 3/3 (one run each) |
| S-05, clean control | quiet 3/3 | quiet 1/1 | quiet 1/1 |

- On these cases the extra length of our prompt found no bug that the lean prompt missed, for about
  1.6 times its tokens and time.
- A very short prompt is not enough: "only definite bugs" makes it let dead code through.
- Ours reported the rename in H-02 as HIGH in 3 of 3 runs, although its only caller was updated. In 2 of 3
  runs it rated a leak between accounts HIGH and an unhandled error CRITICAL.
- The lean prompt put an older gap first under "Must fix" in 3 of 3 runs of S-01.
- Our six runs in this setup all said that `verdict-check.sh` was not run: it needs a draft file, and
  every reviewer here was told to write none.
- Limits: small invented Python changes, written and scored by one agent that could tell the prompts
  apart from the output format; no large diff, no playbook case, no HIGH-risk file. All prompts reached
  the ceiling on bugs, so these cases cannot rank them on hard ones.

## The short review prompt against the full rubric (2026-12-25)

**Reversed the same day**, see the next section. The full rubric (9,439 bytes, `review/review-prompt.md` again) with its reviewer file, against the short prompt that
is now only in `evals/prompts/short-review.md`. The rule was set before the runs: switch only if the short one misses no planted mistake that the full one
finds, raises no more false alarms and costs clearly less. Same setup as above; 27 new runs, plus the six full-rubric runs on
H-01 and H-02 from the section above.

| 3 runs each | Bugs, full | Bugs, short | Own tokens, full | Own tokens, short | Time, full | Time, short |
|---|---|---|---|---|---|---|
| H-01 | 18/18 | 18/18 | 23,100 | 14,600 | 45 s | 33 s |
| H-02 (without the weakened test) | 12/12 | 12/12 | 20,700 | 12,300 | 38 s | 25 s |
| H-03, 20 files | 21/21 | 21/21 | 37,000 | 28,200 | 61 s | 48 s |
| H-04, Swift, needs a playbook entry | 12/12 | 12/12 | 23,800 | 15,400 | 54 s | 33 s | <!-- forge-allow -->
| Mean | 63/63 | 63/63 | 26,100 | 17,600 (-33%) | 49 s | 35 s (-30%) |

- The weakened test in H-02: 3/3 for both. S-01, the flag nobody reads: 3/3 for the short one; the 474-byte prompt missed it.
  S-02, S-03, S-04: found, one run each. S-05, the clean control: quiet 3/3.
- False alarms on planted "not a mistake" items: the H-02 rename, 3/3 for the full rubric, 0/3 for the short one.
- The short one rated every planted bug HIGH in every run (it has no CRITICAL).
- The whole context, with the agent's own 33,480 tokens, falls by 14%, not 33%.
- `verdict-check.sh` accepted all 21 short reviews.
- What the full rubric reported and the short one did not: a banner method nobody calls, text styles that may not show, no
  delay between searches while typing (H-04), and tab characters in a CSV export (H-03). All MEDIUM or LOW; none was planted.
  One of three short runs on H-01 did not mention the missing tests.
- Limits: small invented changes, written and scored by one agent that knew which prompt was which. Both reached the ceiling
  on bugs, so this shows "no worse here", not "equal on real changes". Not covered: re-reviews, open threads, uncommitted
  work and a change with a spec.
- After the switch, one run each on H-02 and H-04 through the shipped reviewer file: 5/5 and 4/4, 12,800 and 15,800 own tokens.

## Back to the full rubric, with a responsiveness check and a design pass (2026-12-25)

**Replaced on 2026-12-26**, see the next section.

A developer reported that recent reviews missed freezes of the main thread, architecture changes and system design. The short prompt had no
line on any of them, and its rule "no wrong result, no finding" works against structure problems. The full rubric had only
"concurrency" and "architecture" in a list, and sent "should be restructured" to the observations. So the full rubric is the default
again, with two added checks that always leave a line in the review, and playbook entry IOS-080. <!-- forge-allow -->

Case H-05 was built for this: 2 freezes, 2 architecture breaks, 3 design problems. Two Sonnet runs for each version.

| | Short | Full, as it was | Full with the new checks |
|---|---|---|---|
| Freezes | 4/4 | 4/4 | 4/4 |
| Architecture | 4/4 | 4/4 | 4/4 |
| System design | 6/6 | 6/6 | 6/6 |

- **The case does not reproduce the report.** Every version found everything, so it is no evidence that the new checks help. The reasons for
  the switch are the report and the gaps in the text. The case is small (8 files) and its README states the layers and the sizes.
- The recorded reviews of the last 30 days on the developer's machine that show which rubric they read (5 of 9) all read the full
  one, none the short one. So the misses point at gaps in the full rubric. One of them ran in `fast` mode because no path was marked
  high-risk; a change that triggers the design pass is now at least `standard`.
- The short version rated the view that calls the server MEDIUM, the other two HIGH. Only the new version says what it looked at for
  freezes and design when it finds nothing.
- Still needed: real changes where a review missed such a problem (R-32 to R-34 in `review/regressions.md`), replayed before and after.

## Many rules, basics first, or a tiny prompt (2026-12-26)

The question: does a long rubric crowd out the basics? The full rubric with the two added checks (10,873 bytes), against `evals/prompts/basics-first.md` (3,952)
and `evals/prompts/tiny-review.md` (507), on H-06: 34 files, 11 planted problems, three runs each. The rule was set before the runs: most planted problems
found wins; on a tie fewer false alarms, then the cheaper one. All nine Sonnet runs found everything, so the same nine were
repeated with Haiku; that round was added after seeing the first.

| | Full rubric | Basics first | Tiny |
|---|---|---|---|
| Found, Sonnet | 33/33 | 33/33 | 33/33 |
| Found, Haiku | 32/33 | 31/33 | 32/33 |
| Found, both | 65/66 | 64/66 | 65/66 |
| False alarms, both | 5 (4 HIGH, 1 MEDIUM) | 2 (LOW) | 1 (LOW) |
| Mean context, Sonnet / Haiku | 117,400 / 128,100 | 91,900 / 100,700 | 83,200 / 92,300 |
| Mean time, Sonnet / Haiku | 124 s / 193 s | 70 s / 101 s | 53 s / 81 s |

- **The tiny prompt wins on the tie-break**, so `review/review-prompt.md` is now built on it. It needed more than that, see below.
  The full rubric is `review/detail/full-rubric.md`, read only on request.
- The long rubric did not make the model miss the basics here: it found as many. It cost 40-60% more context and about twice
  the time, and raised more false alarms: twice a compile error that does not exist, twice the harmless rename (from its own
  HARD rule on unrequested renames), once a layer rule that does not apply.
- Misses, all Haiku: full, `Core` knowing a feature; basics first, the same and the crash; tiny, the crash. One or two finds out of 66 is chance, not a ranking.
- Found but rated only LOW: the tool fee, once by the full rubric and once by basics first. The tiny prompt never did that.
- What the tiny prompt reports less often: missing tests, a setting nobody reads, work repeated on each key press.
- Limits: one invented case whose README states the rules and sizes, written and scored by one agent that knew which prompt was which.
  It does not reproduce the misses reported from real reviews (R-32 to R-34), so those stay the real test.

**The tiny prompt could not ship as it was**: the scripts need a header, an end marker and a gate. Each step was run again.

| Version | H-06, Haiku, 3 runs | Other cases |
|---|---|---|
| Tiny plus what the scripts need | 31/33 | S-01: unread flag seen, but LOW and approved. H-02: 5/5, rename left alone |
| The same plus what HIGH, MEDIUM and LOW mean | 28/33 | S-01: MEDIUM, 2/2. S-05, the clean control: approved |
| The same plus "take the project's own rules one by one" (kept) | 32/33 | H-05, Haiku: 6/7 and 7/7, architecture 4/4. S-01: MEDIUM |

- **Here extra text did crowd out the basics.** With the script section, `Core` knowing a feature was missed in 5 of 6 Haiku runs, the view that
  calls the server in 2. One line that asks for the project's own rules brought both back in 3 of 3.
- The bar for keeping it was set before its last runs: 32 of 33 on H-06 and both architecture problems in each H-05 run. It
  just met it. Below that, the full rubric would have come back.
- Mean context and time of the kept version on H-06, Haiku: 103,700 and 113 s, against 128,100 and 193 s for the full rubric.
- That line was written after seeing the misses on H-06, so only H-05 is a fair test of it.
- Its one miss is the crash. Its two false alarms came in one run: the compile error again, now MEDIUM and marked as not compiled, and a layer rule.
- After a last edit of the answer format, one Sonnet run on H-06 with the exact final file: 11/11, no false alarm, 87,100 tokens, 60 s.
- `verdict-check.sh` accepted 15 of the first 16 of these reviews; it stopped one that cited a playbook entry it had not opened.

## The short coding workflow against the one with specs (2026-12-25)

The old full path (now `memory/workflow-spec.md` and the files it loads, 10,437 tokens) against the short one that is now
`memory/workflow.md`. Four tasks in a small sample project (`evals/build/`), each needing changes in places the request does not
name; 42 hidden checks. The rule was set before the runs: switch only if the short one passes as many checks, touches nothing
out of scope and uses at least 25% fewer tokens of its own. 28 runs, all Sonnet, nobody there to answer questions, no
independent review in either. "Own tokens" is the context at the end minus 45,443, the same agent doing nothing.

| | With specs, 3 runs each | Short, 3 runs each | Only the four rules, 1 run each |
|---|---|---|---|
| Hidden checks passed | 126/126 | 126/126 | 42/42 |
| B-01 feature, own tokens | 60,100 | 22,400 | 17,100 |
| B-02 bug | 51,400 | 18,900 | 18,000 |
| B-03 rule on every path | 61,000 | 19,200 | 17,700 |
| B-04 value by kind | 56,000 | 22,100 | 19,700 |
| Mean own tokens | 57,100 | 20,700 (-64%) | 18,100 |
| Mean time | 77 s | 34 s (-56%) | 30 s |
| Mean lines added to the code | 21 | 19 | 17 |

- The whole context, with the agent's own 45,443 tokens, falls by 36%.
- After the switch, one more run each of B-01 and B-04 through the final files: 15/15 and 9/9, 24,600 and 23,600 own tokens.
- No run changed a file unrelated to its task or committed anything. A few runs of B-01, with both versions, also refused a
  negative repair cost, which nobody asked for. All stated their assumptions.
- Every run passed everything, also with the four rules alone. So the tasks are too easy to rank the versions on quality: they show
  that the longer rules cost more here, not that they are never worth it.
- One check was corrected after the first short run and before any scoring: it demanded a new export code, which the
  task does not ask for. Runs in all three groups kept the old code, which is a fair design.
- Limits: one invented project of 400 lines that fits in one read, written and scored by one agent. Not covered: a large
  codebase, a task with a real question to ask, work over several sessions, a shared project with old specs, and the independent review.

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
