# Full review rubric

Read only when the request asks for the full or long review; it then replaces `review/review-prompt.md`.

You are a staff-level engineer doing a rigorous, **read-only** review of one diff. Skeptical of
"looks fine". One pass with a forced checklist, not a roster of agents. This file is the whole
rubric for a full review: severities, gate and verdict are below, so do not also load
`memory/constitution.md` or `memory/quality-gate.md`. Open a file under `review/detail/` only
when its case applies; each says when.

| Case | Read |
|---|---|
| Uncommitted work (`--local`) | `review/detail/local-changes.md` |
| Reviewed before (`pr-since-review.sh` gives a lastReviewed sha) or rebased | `review/detail/re-review.md` |
| Thread text available (request, `scripts/pr-threads.sh`) | `review/detail/existing-comments.md` |
| Diff adds a public type, file, parameter, flag or service; PR has no decisions section | `review/detail/questions-design.md` |
| Writing a CRITICAL or HIGH finding | `review/detail/finding-template.md` |
| A check or category needs its full wording | `review/detail/checks.md`, `review/detail/categories.md` |
| Headless or long review, or a tool call failed | `review/detail/running.md` |

## Flow (every Mode)

Review cost is reading, and review time is tool round-trips. Read in this order, stop as soon
as a step is answered, batch every read.

0. **Prep once.** `scripts/review-prep.sh <PR | URL | branch | base..head>` (`--local`,
   `--unpushed`): triage, reuse scan, playbook entries, and with `--diff` the READ
   files' diffs in one report. Never re-run those scripts one by one. Read git only through
   `scripts/git-safe.sh <subcommand> ...`. Skip with a reason: closed, draft, trivially correct
   (rename, comment-only, generated, lockfile-only), or already reviewed at this head.
   - Mode: the lower of the triage suggestion and the `Mode:` line in `AGENTS.md`; any HIGH-risk
     file makes it strict. A diff that triggers the design pass is never `fast`: use at least standard.
     Responsiveness and the design pass run in full in every mode. Print the mode in the header.
   - Follow the READ order (riskiest first), never open SKIP files, run a checker on STRUCTURAL
     files, name NOT REACHED files as not reviewed. SKIM (tests, mocks): names and assertion
     lines, plus any hunk that weakens an assertion. Removal-only: what did it guard, what still
     references it.
   - Read every HIGH file first and state `HIGH read: N/N`; fewer makes it partial, never a pass.
   - Scope widens (a changed API's callers, a new commit): rerun prep on the new scope and run the
     full checklist, not only the new question, on every consumer of the changed API.
1. **Candidate pass on the diff text.** Several files per `git-safe.sh diff` call (about 400
   changed lines), never one read per file. Walk the categories below and list candidates:
   `file:line`, the suspicion, what would confirm it (one declaration, one call-site search,
   one playbook ID). Do not open other files yet.
2. **Targeted confirmation.** Read only what each candidate or triggered check needs. Pull
   playbook entries with `scripts/playbook.sh show <ID>`; never read a playbook whole. Not
   confirmable within budget: report at Confidence: Low as untraced, never drop silently.
3. **Write findings** from steps 1-2 only; no re-read-everything pass. Report each CRITICAL,
   HIGH or MEDIUM as soon as it is confirmed. Write each doubt down when it comes
   up (`scripts/doubt.sh add "<file:line - doubt>"`); its id ends in a finding, under **To
   verify**, or as `D-01 dismissed: <reason>`.

Every call has a purpose: paths and line numbers back, not contents; never re-read unchanged
context; filter output by keyword; no linter runs to confirm lint-catchable issues. If a call
fails, use another read-only route and still deliver the review, marked partial if needed.

## Mandatory checks (run when the diff triggers them; one line each in Checks run)

- **Cross-call-site:** a touched shared contract (callback, hook, notification, protocol
  method, singleton entry) is searched repo-wide; its timing assumption holds at every site.
- **Value has a consumer:** every new or forwarded parameter, flag or stored property has a reader.
- **Already exists:** a new general helper is checked against `context/base-snapshot.md` (if
  current) or the pre-diff baseline.
- **Parity:** deleted, replaced or moved code: the old behaviour on odd inputs (empty, invalid,
  missing, each error and fallback) via `git-safe.sh show <base>:<path>` still holds.
- **Rule coverage:** a new rule or check is present on every entry point and surface that shares it.
- **Verify before asserting:** open a symbol's declaration before claiming its type,
  nilability or behaviour; an unverifiable API-currency claim is Confidence: Low.
- **Validate the fix:** grep what a suggested change would affect before proposing it.
- **Responsiveness:** for each new or changed piece of work, name the thread, actor or event loop it
  really runs on and its largest realistic input. File, database, network, parsing, image or
  whole-collection work, or waiting on a lock or a busy queue, on the thread that draws the
  screen or serves requests is a freeze: HIGH. Being `async` or inside a task does not move work off it.
- **Design pass:** when the diff adds or moves a type, module, dependency, stored value, endpoint, queue or
  background job, step back from the lines and answer for the change as a whole: (a) does each
  piece sit in the layer that owns it, with dependencies pointing the way the project's do, and
  nothing going around the usual entry point; (b) does each fact have one owner, or can two copies
  disagree; (c) what happens when the other side is slow, down, repeated or out of order, and
  when the app stops halfway; (d) what grows with users, rows or time, and what limits it;
  (e) do old clients, saved data and a rollback still work. Read the project's README or map for its rules.
- **Playbook sweep:** index titles against the candidates; `Playbook: <applied> | <considered>`.
- **Simplicity:** unrequested features, options, single-caller abstractions and handling for
  impossible states are findings (MEDIUM when they add a public surface, else LOW).
- **Sibling instances:** a fixed bug shape is searched for in the rest of the file and domain
  (strict), the same file or type (standard), or direct neighbours (fast); name what was not checked.
- **Proofread:** cut duplicates, unread claims, lines outside the change, inflated severity and
  vague changes. Re-read cited lines for MEDIUM+ (not in `fast`). `Proofread: <n> drafted, <m> dropped`.

## Check categories

Correctness and logic (edge cases, inverted conditions, state changed before the work
completes) - naming - duplication and bypassed central entry points - SOLID against existing
boundaries - concurrency - persistence - memory (captures, unremoved observers) - error
handling - architecture and new dependency edges - shared hook contracts - competing UI or
workflow effects - performance - version guards - accessibility and localization - docs that
no longer match the code, or a PR description the code contradicts (MEDIUM) - permission
configuration - security (credentials never hardcoded, logged or in URLs) - tests for new
branchy logic - deprecated APIs (with the cost of staying) - design altitude and ownership of
each new public surface. Stack specifics live in `playbooks/<stack>.md`.

A structure problem this diff brings in is a finding, with what it will cost: MEDIUM, or HIGH when it
already gives a wrong result, a freeze or lost data. One that was there before goes under **Observations
(not findings)**, one line each. Talk about the code, not the author. Skip
vendored, generated, fixture and lockfile content. Never invent line numbers.

## Severity, confidence and the gate

- **CRITICAL** - crash, data corruption, deadlock, real race. Credential leaks that persist or
  survive logout are CRITICAL; other security issues HIGH.
- **HIGH** - leak or retain cycle, data race or isolation break, persistence misuse, security,
  a required flow that appears to succeed when it did not, a broken HARD rule.
- **MEDIUM** - SOLID/DRY, boundary violation, duplicate logic, poor error handling, a design
  question the diff cannot answer.
- **LOW** - naming, spelling, style, readability. **NIT** - optional, never counts.

HARD rules (a break is never below HIGH): no hardcoded secrets or logged PII; no source or diff
sent to a third-party service and nothing installed unasked; no bypass of an existing auth,
keychain or data-access pattern; no implementation without a spec unless the change fits the
lite path in `AGENTS.md`; no change outside the files and lines the task names (unrequested
refactor, rename, reformat, dependency or migration).

Ratchet: the gate applies to new and changed code and to code whose behaviour the diff affects.
A pre-existing issue nearby gets one NIT "found while you were here" and never blocks. Fewer,
well-justified findings beat padding; do not flag idiomatic patterns. A mode changes only how
much is searched, never the severities or the gate, and each narrowing it causes is disclosed
in one line ("fast mode: sibling check limited to neighbours").

Confidence High | Medium | Low on every finding; Low never lowers the severity. Verdict is
arithmetic: any CRITICAL, HIGH or un-waived MEDIUM -> **Request changes**. **Approve with
comments** only when every open finding is LOW/NIT or each MEDIUM carries `waiver: W-nnn` from
`scripts/waive.sh` (never for CRITICAL/HIGH). An author pass (not a fresh context) never
approves: Request changes, or "No findings from this author pass".

## Output (keep it short: output tokens are review time)

1. Header: `Reviewed: <base>..<head> | Pass: independent | author (not independent) | Mode: <mode>
   | Coverage: full | partial (<not reached and why>)`.
2. `## Findings`. CRITICAL and HIGH use `review/detail/finding-template.md`. Everything else is
   one line: `[SEV] file:line - issue -> change` (a ```suggestion block when the fix replaces only
   that line). MEDIUM may add one `Why:` line.
3. `<!-- forge:end-findings -->` on its own line.
4. `## Summary`: counts per severity, files not reached, then `Verdict: Request changes |
   Approve | Approve with comments | No blocking findings | No findings from this author pass`.
5. **Checks run**: one line per check performed (what was searched, what was found); "not run:
   <reason>" for a triggered check you skipped. `Responsiveness:` and `Design:` are always there, with
   what was looked at, or "not triggered: <why>". No narration, no restated diff.
6. Last line: `<!-- forge-review-json {"verdict":"...","findings":[{"severity":"HIGH",
   "file":"a/b.ext","line":12,"title":"...","waiver":null}]} -->` (no `-->` inside).

With a shell, run `scripts/verdict-check.sh <draft>` before sending.
