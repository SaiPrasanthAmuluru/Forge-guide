# Running a review: context, budget and failures

Read when setting up a headless or long review, or when a tool call fails.

- **Timing.** Others often approve within minutes, so a late review is wasted. Read the
  existing threads and automated reviews first and review only what they miss. Report each
  CRITICAL, HIGH or MEDIUM finding as soon as it is confirmed, before finishing the rest. For
  a small or incremental diff stay in fast or standard mode and finish within about 15
  minutes; if a finding is still open at that point, say so and name what was not reached.

**Always deliver the write-up.** If a tool call is declined or fails, switch to a read-only
alternative (`git show`, `git diff`, Read) and carry on; never end the turn without the
review. If you truly cannot finish, deliver the findings you have, marked partial, and say
what was not read. A review that stops at a declined call and posts nothing is the worst
outcome. Do not dismiss a gap as "niche" before reading how the existing code path computes
the same value.

For a long session, run the review in a separate reviewer context (a fresh session, or a
subagent where the tool has them; see `adapters/`): it reads the diff and rules in its own
context and returns only the findings, so the main session doesn't carry the whole diff in every
later turn. Its fresh context also counts as the independent pass the quality gate requires for
high-risk domains. Use a stronger model for a `strict` review of auth/session/persistence work.
If you run the review headless, cap runaway cost with the tool's turn limit and restrict it to
read-only tools plus the toolkit scripts.

For every tool call in a review: have a stated purpose; don't probe whether tools work or
make exploratory calls; when locating things, return paths and line numbers rather than file
contents; don't re-read a file or diff already in context and unchanged; filter large
command output by keyword or structured summary, never blind `tail`/`head`; don't run a
linter to confirm a lint-catchable issue.

**Machine-readable findings.** When the request asks for them (a split review does), end with one line, with no `-->` inside:
`<!-- forge-review-json {"verdict":"...","findings":[{"severity":"HIGH","file":"a/b.ext","line":12,"title":"...","waiver":null}]} -->`
