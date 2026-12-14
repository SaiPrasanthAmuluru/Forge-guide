# Check categories in full

Read the item for one category when a candidate needs its full wording.

1. **Correctness & logic** - off-by-one, inverted conditionals, incorrect optional handling,
   edge cases (empty/nil/zero/boundary), unreachable/dead branches (trace the value that
   gates a branch back to where it's constructed before calling it unreachable), API
   misuse, state mutated before the operation it represents actually completes,
   non-deterministic/positional access on a collection where a specific element was meant.
2. **Naming & spelling** - typos, misleading names, inconsistent naming for the same
   concept, double negatives that defeat a semantic helper's purpose.
3. **DRY / duplication** - copy-pasted logic in the diff; logic duplicating something
   already in the codebase (name the existing symbol and location); a new helper
   reimplementing an existing one under a different name; bypassing an existing centralized
   entry point (coordinator/adapter/facade) instead of going through it.
4. **SOLID** - SRP/OCP/LSP/ISP/DIP violations, checked against the module boundaries the
   codebase already establishes.
5. **Concurrency** - race conditions on shared mutable state, missing synchronization,
   check-then-act races, unstructured background work with no cancellation, isolation
   violations. See the stack playbook for concrete patterns.
6. **Persistence layer** - context/transaction confinement, unsafe cross-thread object
   passing, batch operations that skip integrity/cascade rules, pagination strategy at
   scale. See the stack playbook.
7. **Memory management** - missing weak/unowned capture in closures stored beyond the
   current scope, observers/subscriptions added without a corresponding removal.
8. **Error handling** - unchecked forced unwraps/casts on realistically-nilable values,
   empty catch blocks, errors thrown but undocumented at the call site.
9. **Architecture / module boundaries** - layer violations relative to the codebase's
   established architecture, new dependency edges (especially cycles), business logic in
   the wrong layer.
10. **Shared callback/hook contracts** - see the mandatory cross-call-site check above.
11. **Competing/mutually-exclusive UI or workflow presentation** - a path that can trigger
    more than one mutually-exclusive effect without checking precedence, especially when
    one path is mandatory/blocking and another optional.
12. **Performance & algorithmic complexity** - nested iteration that could use a
    Set/Dictionary lookup, redundant recomputation, sentinel values instead of proper
    optionality, missing handling for large-input edge cases.
13. **Availability / version guards** - new API usage requiring a later platform version
    than the project's minimum target, without a guard; a guard's fallback branch that's
    empty or silently drops the feature.
14. **Accessibility & localization** - new user-facing UI missing accessibility support or
    bypassing the established localization mechanism, when the surrounding code has it.
15. **Documentation completeness** - non-trivial new public API surface without a doc
    comment (LOW); a doc comment that no longer matches the code after this diff (MEDIUM -
    wrong is worse than absent). Also compare the PR description / commit message against
    the diff: a stated scope the code contradicts (e.g. "open requests" while the code also
    allows approved ones) is MEDIUM.
16. **Permission & capability configuration** - see the stack playbook; treat with source
    code rigor, not "just config."
17. **Security** - input validation, auth checks, secrets/credentials (never hardcoded,
    never logged, never in a URL), injection risks. Token/credential findings default to
    CRITICAL if they can leak/persist insecurely/survive logout, HIGH otherwise.
18. **Testability & tests** - new branchy/edge-case-heavy logic with no corresponding test;
    hard-to-test code introduced where dependency injection was already established;
    existing tests passing is not proof new logic is correct (see stack playbook).
19. **Platform API currency & genuine modernization** - flag deprecated/superseded APIs
    (verify against official docs per the mandatory check above) and *genuine* refactor
    opportunities (an actual safety/clarity win, not stylistic churn). State the minimum
    version a suggested replacement needs and the concrete cost of leaving the old pattern -
    no concrete cost means NIT, not MEDIUM.
20. **Design altitude & ownership** - for each new public type, parameter, flag, file or
    service the diff introduces: why does it belong here, who should own this decision,
    could it be avoided or kept internal? Where ownership or permission is decided from
    data ("this action is self-only"), is it checked against the loaded record rather than
    inferred from an absent id? A design question the diff cannot answer is a
    MEDIUM finding at Confidence: Low or Medium, worded as the question to be answered;
    waivable like any MEDIUM. A design the author wrote is the likeliest to pass
    unquestioned - this is the category an independent pass exists for. Also look for a decision
    reversed between pushes: for a type or contract the PR touches, `git log --oneline
    <base>..<head> -- <file>` and the per-commit diffs show it going A to B and back to A. Raise
    that as a design question at MEDIUM; an earlier approval of either direction does not
    settle it. If the history is squashed, write "reversal check: not possible - single commit".
