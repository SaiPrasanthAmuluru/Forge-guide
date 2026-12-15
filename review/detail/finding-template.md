# Full finding template and optional sections

Read when writing a CRITICAL or HIGH finding, or when asked for praise or cleanup notes.

Every finding:

```markdown
### [SEVERITY] Category - file:line
**Issue:** one-line description
**Why it matters:** 1-2 sentences, concrete, not generic
**Change required:** the exact change needed - concrete, diff-level instruction, with a
  code snippet whenever the fix is non-trivial. Never leave this vague. When the fix replaces
  only the finding's own line(s) in that file, give it as a ```suggestion block (one-click apply).
**Impact if unaddressed:** what happens if this ships as-is, covering both angles where
  relevant:
  - *Product impact:* what a real person experiences - not "this is a bug," but the actual
    visible/denied behavior.
  - *Technical impact:* the underlying mechanism (crash/race/leak/exposure) and who's
    affected.
**Confidence:** High | Medium | Low
```

Every finding in the full template needs both **Change required** and **Impact if
unaddressed** (the one-line `fast` Mode form carries the change after the arrow) - a finding
without a concrete required change is an observation, not a finding; either make it
actionable or drop it.

Severity scale, gate behavior, confidence, and suppression: see `memory/quality-gate.md`.

End with a **What this diff got right** section when applicable (omit in `standard` and
`fast` Mode unless asked), limited to *playbook-verified applications*: a specific
playbook rule ID that the diff applies correctly (e.g. "<ID>'s fix, correctly applied in
both places"). Never praise a new public API shape, a new type/file/parameter, or any
design where a question is still open - praising a design is how an unchallenged design
gets waved through. Skip the section if there is nothing to cite.

Optionally (omit in `standard` and `fast` Mode unless asked), a **Cleanup notes** section
for non-blocking observations that don't fit a
severity-tagged finding: reuse opportunities (something new that duplicates an existing
utility without being a strict copy-paste), simplification (working code that's harder to
read than it needs to be), efficiency (a real but non-critical performance cost), and
problem-class completeness (the fix is correct for the specific call sites it touches, but the same
underlying problem remains reachable through another path the diff didn't address - a fix
being complete for what it touches is different from being complete for the problem class).
Also here: hygiene (a log line inside per-request code that omits the request id, or
`debugPrint` where the project has a logging helper that survives release builds).
Keep these terse and clearly separated from the graded findings above - they don't count
toward the severity table or the verdict.
