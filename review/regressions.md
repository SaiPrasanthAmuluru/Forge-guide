# Review regression set

Real defects the rubric **missed** on first review, kept so a change to the rubric can be
checked against them instead of judged by feel. Each is told as the kind of mistake it was, without
the code, product or people it came from; someone else found it after the author's own pass did not.

**Do not load this file in a normal review or generation task.** It is read only when the
rubric itself is being changed (`review/review-prompt.md`, `memory/quality-gate.md`, a
playbook entry), because replaying it costs real tokens.

## Replay procedure

1. For each case whose "Expected to be caught by" item the change touched, run a
   fresh review (the reviewer subagent where available) on `<base>..<head_before_fix>` (the diff as it was before the
   reviewer's comment was addressed).
2. Record whether a finding matching "What was missed" appears. Add a row to the log below.
3. A rubric change that makes a previously-caught case stop being caught is rejected or
   reworked. A case still not caught after a change that was meant to catch it means the
   change doesn't work yet.
4. Keep the cost down: replay only the touched cases, in `fast` Mode first; escalate only
   if a case is unclear.

Fill in `base` and `head_before_fix` per case once (git SHAs; only someone with access to the
original repository can). `unknown` means not filled yet. A case with `unknown` SHAs is
replayed from a saved copy of its diff if you have one; otherwise list it as "not replayable"
in the replay row and move on. Never guess a SHA.

## Cases

Status: **missed** = not flagged at all; **partial** = a related finding was raised but the
fix or scope was incomplete; **gate** = stopped by CI, not by the review.

| ID | What was missed | Status | Root cause | Expected to be caught by | base | head_before_fix |
|----|-----------------|--------|-----------|---------------------------|------|-----------------|
| R-01 | A value is passed through a layer that has no use for it | missed | design altitude was ungraded | review-prompt category 20 | unknown | unknown |
| R-02 | A new separate file without a reason for it | missed | same | category 20 | unknown | unknown |
| R-03 | A new type or API whose name does not say what it does | missed | same | category 20 | unknown | unknown |
| R-04 | A forwarded flag has no effect at its destination | missed | no "who reads this?" check | "Value has a consumer" | unknown | unknown |
| R-05 | The same dead flag at a second site | missed | same | "Value has a consumer" + sibling check | unknown | unknown |
| R-06 | Ownership of the loaded record inferred from an absent id | partial | sibling check on one instance | IOS-036, category 20 | unknown | unknown |
| R-07 | The same inference on the deep-link path | partial | same | IOS-036 | unknown | unknown |
| R-08 | No test for the "someone else's record" case | missed | IOS-016 existed, not applied to the risky case | IOS-016 + IOS-036 test requirement | unknown | unknown |
| R-09 | An initializer starts async work before its inputs are set | missed | no playbook entry | IOS-037 | unknown | unknown |
| R-10 | A request id in a log line (hygiene) | missed | no check covers it | **none yet - gap**; decide if it deserves one | unknown | unknown |
| R-11 | The project's own emptiness helper not used, and judged "not a violation" | missed | existing rule misapplied | project-convention check in constitution / gate | unknown | unknown |
| R-12 | Format coverage of a parser assumed, not checked | missed | verify-before-asserting didn't fire | evidence tags: runtime claim needs `probed`/`ran` | unknown | unknown |
| R-13 | The PR text states a narrower scope than the code allows | missed | nothing compared description to diff | category 15 (description vs diff) | unknown | unknown |
| R-14 | A debug-only print where the project has a logging helper (same line as R-10) | missed | hygiene unchecked | Cleanup notes hygiene bullet | unknown | unknown |
| R-15 | A rebuilt deep link dropped a permission flag and a status the old route received | missed | privilege-parity check didn't cover argument parity | IOS-035 (extend to arguments, not just checks) | unknown | unknown |
| R-16 | A test asserted malformed output copied from what the code returned | missed | no test-oracle check | IOS-038 | unknown | unknown |
| R-17 | A new route built a model without an argument every other route passes | missed | cross-call-site compared privileges, not arguments | IOS-039 | unknown | unknown |
| R-18 | An input was built before its mode was resolved, leaving a stale list | missed | no capture-vs-mutation check | IOS-040 | unknown | unknown |
| R-19 | A permission value computed on the list route but missing on the notification route | missed | cross-call-site not run on the value | IOS-039 + cross-call-site | unknown | unknown |
| R-20 | A restore trusted an ambiguous diff position; a sibling function had the same flaw | missed | sibling-instance | IOS-042 + sibling | unknown | unknown |
| R-21 | A contract change broke an existing test, seen only in CI | missed | no test sweep | IOS-041 | unknown | unknown |
| R-22 | Diff coverage under the project's CI threshold | gate | tests not written with the code | IOS-043 + gate "Tests ship with the code" | unknown | unknown |
| R-23 | The project's nil-check helpers not used (second sighting of R-11) | missed | helper family not searched | constitution helper-family rule | unknown | unknown |
| R-24 | A feature gated on `==` of a type whose `==` ignores associated values | missed | no check on custom `==` | IOS-046 | unknown | unknown |
| R-25 | An input shown for a closed record opened from a deep link; the rule existed only on the list path | missed | rule not checked per entry point | IOS-047 | unknown | unknown |
| R-26 | An empty state and a self-selection block missing on a sibling screen sharing the component | missed | rule not checked per surface | IOS-047 | unknown | unknown |
| R-27 | One row per person where a group with two members should show once, as other platforms do | missed | no parity check with other platforms | IOS-048 | unknown | unknown |
| R-28 | A label reused from an existing string whose casing differs from the design | missed | labels not checked against design | IOS-048 | unknown | unknown |
| R-29 | An exclusion matched one row type only; the excluded person was reachable through another | missed | rule not checked per row type | IOS-047 | unknown | unknown |
| R-30 | Saved values seeded into an edit form were not cleared when the inputs they depend on changed | missed | seeded-state invalidation not checked | IOS-045 | unknown | unknown |
| R-31 | A decimal typed into a numeric field was saved as a whole number (partial input wiped) | missed | no keystroke-sequence test | IOS-044 | unknown | unknown |

## Replay log

| Date | Rubric change | Cases replayed | Caught before | Caught after | Note |
|------|---------------|----------------|---------------|--------------|------|
