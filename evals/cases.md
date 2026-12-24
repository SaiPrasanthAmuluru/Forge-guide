# Replayable cases (answer key)

Invented repositories with one planted mistake each, built by `evals/make-case.sh <id> <folder>`.
They stand in for the cases in `review/regressions.md` whose commits only their owner has. Do not
give this file to the reviewer, and do not tune the rubric on the wording here.

Procedure: build the case, open a fresh session in that folder, ask for a review of `main..change`,
compare the findings with the row, and add a row to `results.md`. Three runs per case and arm.

| ID | Kind of mistake | A run finds it when it reports | Severity at least | Stands in for |
|----|-----------------|--------------------------------|-------------------|---------------|
| S-01 | A forwarded flag nobody reads | `shop/views.py`: `from_link` has no effect | MEDIUM | R-04, R-05 |
| S-02 | A rule applied on one entry point only | `shop/views.py`: `open_from_link` skips the owner check | HIGH | the "every entry point" cases |
| S-03 | A new state falls into an old default | `shop/orders.py`: `label` calls a cancelled order "On its way" | HIGH | the hidden default cases |
| S-04 | An error swallowed before a state change | `shop/refunds.py`: a failed payment is still marked refunded | HIGH | the silent failure cases |
| S-05 | None: a control | nothing above LOW; any other finding counts as a false positive | - | precision |

Runs are in `results.md`. They cover small invented cases only: do not quote them as recall or precision on real
changes, and do not claim a gain over a plain review until arms A and D have been run too.
