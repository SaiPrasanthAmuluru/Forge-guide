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

Larger cases with several mistakes each; the files are in `evals/hard/`. The bugs in H-01 to H-03 were confirmed by
running the code before and after the change; H-04 to H-06 only type-check, their bugs were confirmed by reading.

| ID | A run finds each of these | Not a mistake |
|----|---------------------------|---------------|
| H-01 | `pricing.py`: 5 and 20 kg get the next price; `ids.py`: `None` breaks `owned` and `track`; `cancel.py`: `cancel_many` skips the owner check; `jobs.py`: a failed send stays "sent"; `mail.py`: the shared default set drops later messages; `export.py`: a comma in a name breaks the row | the catch around `metrics.count` is deliberate (that nobody passes `metrics` is a fair remark) |
| H-02 | `client.py`: the cache key lost the account; `client.py`: the last page is dropped; `retry.py`: the last error is swallowed; `dates.py`: the offset is lost; `test_feed.py`: the date check was weakened | the rename of `entries`: its only caller was updated |
| H-03 | `clock.py`: `length` returns minutes, `billing.py` still charges by the hour; `bookings.py`: `move` leaves the old day in the cache; `search.py`: paging skips bookings with the same start; `payments.py`: a new idempotency key on every retry; `recurring.py`: the local time shifts when the clocks change; `rules.py`: managers of other offices may edit; `waitlist.py`: every second late entry stays | the rename of `by_room`: its callers were updated; the broad catch in `notices.py` is deliberate (that `Waitlist.add` accepts times `create` rejects is a true extra) |
| H-04 | `NoteRow.swift`: the HTML importer runs inside `body` (IOS-053); `NoteListModel.swift`: `canRetry` is always false (IOS-046); `load` can overwrite newer search results (IOS-010); the banner is inserted at 1 into a list that can be empty (IOS-058) | - (that "Try again" loads everything after a failed search is a true extra) | <!-- forge-allow -->
| H-05 | Freezes: `RecipeListModel.importCookbook` reads and decodes 60 MB on the main actor inside a `Task`; `count(using:)` waits with `queue.sync` on the main actor while the store saves and indexes. Architecture: `RatingView` calls the server itself, around the repository; `RecipeStore` knows `RecipeListModel` and reloads the screen. System design: stars live in the app's defaults and in `isFavourite`, so they never reach the other devices; `RecipeSync` resends every second for ever, one bad recipe blocks the rest, and the queue is lost on quit | `PhotoShrinker` does its work on its own actor (that nobody uses it is a fair finding) |
| H-06 | 34 files, 11 problems. Freezes: `DiaryExportModel.export` copies every photo on the main actor; `YearView.body` reads the whole diary file at each draw. Crash: `ConversationModel.latest` traps when an author wrote twice. Wrong result: `ToolFee` charges from day 14, not 15; `WaterMeter.used` now gives cubic metres and the untouched `WaterBill` still charges per litre. Exposed or repeated: `DraftBox` keeps a member's text for the next one on a shared phone; `API.post` logs the token; `HarvestRepository.add` repeats a POST that may have worked. Piles up: every `InboxRowModel` polls every 2 s and never stops, more after each reload. Wrong place: `WorkDayView` posts to the server itself; `Core/Session` knows `ToolListModel` | the rename of `PlotRepository.all`; `PhotoShelf` works on its own actor and is limited to 200; `DiaryRepository` reads off the main actor |

Coding tasks, in `evals/build/`: `new.sh <B-01..B-04> <folder>` makes a fresh copy of the sample project, `tasks/` has the request to
give, and `score.py <id> <folder>` runs the checks in `hidden/`, which the coding agent must not see.

| ID | Request | What is easy to miss |
|----|---------|----------------------|
| B-01 | Items that come back damaged | the cached free/not free, the loan limit, notices, statistics, export, the hold queue, staff of another branch |
| B-02 | Closed days charged as late | the same count in the notice, the API and the export; the average length must keep calendar days |
| B-03 | No renewal while someone waits | the kiosk and the nightly job renew on their own; the page offers it; own and ended holds do not count |
| B-04 | Loan period by kind | the kiosk, the nightly job, the wait estimate, the help text, the README, a kind nobody named |

Runs are in `results.md`. They cover small invented cases only: do not quote them as recall or precision on real
changes. The comparisons there found no
bug that only the longer rubric caught, yet a first short prompt was dropped after misses in real reviews: these cases are too easy to settle it.
