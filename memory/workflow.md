# Coding workflow (full path)

For any change beyond the lite path in `AGENTS.md`, whose four rules and hard limits still apply. This file is enough:
load the other files it names only when their case comes up.

## 1. Understand

1. Read the project's README or rules file and the code the request touches, end to end: what starts it, what it
   changes, who reads the result.
2. List every place the change must hold. Search for each function, constant, status and text you will change, and for code
   that does the same thing on its own without calling it: other entry points, jobs, exports, messages, caches,
   counts, fixed texts, every way to delete, all parts of a request, users without the feature. A new state or kind
   needs a decision at every place that handles the old ones.
3. Search for a helper before writing one, and read two uses of anything you will call.
4. For a bug: name the cause in one sentence and reproduce it in a test first. Look for the same mistake elsewhere.
   Before changing a shared function, check that its other callers want the change too.

Open only when it applies: `scripts/playbook.sh index <stack>`, then `show <ID>`, for a title that fits the change;
`scripts/impact.sh --symbols <names>` when plain search gives too much; `skills/api-integration.md` or `skills/refactor.md`
for those tasks (their checks, not their spec parts).

## 2. Agree

Show a plan of at most 15 lines: how it works today, what will change and where, how each part will be checked,
what you assume. Ask only what the code cannot answer and would change the result, all in one message. Then wait for a yes.
If nobody can answer, take the most reasonable reading, say so and go on.
When the developer asks for a spec, or the work will span sessions, follow `memory/workflow-spec.md` instead of this file.

## 3. Write

- The smallest change that is right at every place on your list, in the style of the code around it.
- Keep existing rules in force on new paths: permission checks, logs, cache clearing, messages.
- Change state only after the step that can fail. New errors must fit what the callers already catch.
- Tests with the change; expected values come from the request or the rules, not from the output.
- No hardcoded secrets, no personal data in logs. Update a text or document your change makes untrue.
- Stop and ask when the code contradicts the plan, or the work needs a part nobody mentioned.

## 4. Check

1. Go through the list from step 1 again against your diff: each place is changed, or you can say why not.
2. Run `scripts/final-check.sh --local` and fix what it prints.
3. Run `scripts/pre-pr.sh --local`: new tests that never run, documents and languages left behind. Changed lines
   are tested up to CI's limit (`--coverage <file>`).
4. Ask for an independent review (`review/review-prompt.md`, fresh context) and fix every HIGH and MEDIUM; have those fixes
   reviewed too. Until it has run, say "independent review pending", not "done".
5. A limit you know about is a finding, not a note: name what goes wrong and let the developer accept it.

Finish with a short handoff: files changed, places checked and left alone, assumptions, what was not run, how to check it.
