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
| R-15 | A rebuilt deep link dropped a permission flag and a status the old route received | missed | permission-parity check didn't cover argument parity | IOS-035 (extend to arguments, not just checks) | unknown | unknown |
| R-16 | A test asserted malformed output copied from what the code returned | missed | no test-oracle check | IOS-038 | unknown | unknown |
| R-17 | A new route built a model without an argument every other route passes | missed | cross-call-site compared permissions, not arguments | IOS-039 | unknown | unknown |
| R-18 | An input was built before its mode was resolved, leaving a stale list | missed | no capture-vs-mutation check | IOS-040 | unknown | unknown |
| R-19 | A permission value computed on the list route but missing on the notification route | missed | cross-call-site not run on the value | IOS-039 + cross-call-site | unknown | unknown |
| R-20 | A restore trusted an ambiguous diff position; a sibling function had the same flaw | missed | sibling-instance | IOS-042 + sibling | unknown | unknown |
| R-21 | A contract change broke an existing test, seen only in CI | missed | no test sweep | IOS-041 | unknown | unknown |
| R-22 | Diff coverage under the project's CI threshold | gate | tests not written with the code | IOS-043 + gate "Tests ship with the code" | unknown | unknown |
| R-23 | The project's nil-check helpers not used (second sighting of R-11) | missed | helper family not searched | constitution helper-family rule | unknown | unknown |
| R-24 | A feature gated on `==` of a type whose `==` ignores associated values | missed | no check on custom `==` | IOS-046 | unknown | unknown |
| R-25 | A state rule applied when a record was opened from a list but not from a deep link | missed | rule not checked per entry point | IOS-047 | unknown | unknown |
| R-26 | A state handled on one screen but not on another using the same component | missed | rule not checked per surface | IOS-047 | unknown | unknown |
| R-27 | A repeated entry in the payload drawn twice where other clients merge it | missed | no parity check with other platforms | IOS-048 | unknown | unknown |
| R-28 | A label reused from an existing string whose casing differs from the design | missed | labels not checked against design | IOS-048 | unknown | unknown |
| R-29 | A filter matched one row type only; a second type opened the same record | missed | rule not checked per row type | IOS-047 | unknown | unknown |
| R-30 | Saved values seeded into an edit form were not cleared when the inputs they depend on changed | missed | seeded-state invalidation not checked | IOS-045 | unknown | unknown |
| R-31 | A decimal typed into a numeric field was saved as a whole number (partial input wiped) | missed | no keystroke-sequence test | IOS-044 | unknown | unknown |
| R-32 | Work on the main thread froze the screen | missed | no check asked which thread the work runs on | review-prompt "freezes", IOS-080 | unknown | unknown |
| R-33 | Architecture-level changes went by without a remark | missed | the rubric sent structure to observations; the short prompt had no such check | review-prompt "the project's own rules" | unknown | unknown |
| R-34 | System design problems went by without a remark | missed | same as R-33 | review-prompt "the project's own rules" | unknown | unknown |
| R-35 | Removing a stored security setting while signed out turned the protection off | missed | known, but written as a "known limit" and not as a finding | `verdict-check.sh` (known limit outside a finding), IOS-087 | unknown | unknown |
| R-36 | Tests for a security rule sat in a target CI never runs | missed | known, but written as a note | `pre-pr.sh` new tests, review-prep "NEW TESTS TO CHECK" | unknown | unknown |
| R-37 | The headers of a request described a newer reading than its body | missed | only the body was checked | IOS-081, workflow step 1 "all parts of a request" | unknown | unknown |
| R-38 | A count stayed old after a delete, on two delete paths | missed | no review before the PR | IOS-081, workflow step 1 "every way to delete" | unknown | unknown |
| R-39 | Users without the feature got a changed request, though the PR said nothing changed for them | missed | only the path with the feature was checked | IOS-081, workflow step 1 "users without the feature" | unknown | unknown |
| R-40 | One null in a list dropped the whole value | missed | no test with a null inside the list | IOS-082 | unknown | unknown |
| R-41 | A fix made after the review copied a component and stopped paging after the first page | partial | the fix got a lighter review than the change | `verdict-check.sh` (branch moved since the review), IOS-086 | unknown | unknown |
| R-42 | Documents and three languages were left behind by a change | missed | documents not searched; the languages were seen but not reported | `pre-pr.sh` documents and languages | unknown | unknown |
| R-43 | An existing test without assertions made untested lines look covered | gate | coverage not looked at before the PR | `pre-pr.sh --coverage` (only when it is given a coverage file) | unknown | unknown |
| R-44 | Two apps fixed the same bug but send different ids | missed | the advice for one was never compared with the other | IOS-085 | unknown | unknown |

## Replay log

| Date | Rubric change | Cases replayed | Caught before | Caught after | Note |
|------|---------------|----------------|---------------|--------------|------|
| 2026-12-25 | Full rubric back as the default, Responsiveness check, Design pass, IOS-080 | R-32, R-33, R-34 | not replayable | not replayable | no commits yet; the invented H-05 was found by every version |
| 2026-12-26 | Short prompt as the default, with a line on the project's own rules; full rubric on request | R-32, R-33, R-34 | not replayable | not replayable | no commits yet; on H-05 and H-06 both freezes and both architecture problems found in every run |
| 2026-12-26 | Coding path: every delete path, whole request, what CI checks, fixes reviewed, known limits are findings | R-35 to R-39, R-41 to R-43 | not replayable | not replayable | no commits; not tested yet |
| 2026-12-26 | Gates and playbook: pass label, moved branch, known limits, `pre-pr.sh`, IOS-081 to IOS-087 | R-35 to R-44 | none by a script | see note | read through, not run on the real changes. A script now stops R-36 and R-42, R-35 when the limit is written down, R-41 when the fix comes after the verdict, R-43 when a coverage file is given. R-37 to R-40 and R-44 rest on somebody applying the playbook entry |
