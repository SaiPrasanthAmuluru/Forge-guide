# Questions for the author and design altitude

Read when the diff adds a public type, file, parameter, flag or service, or the PR has no decisions section.

Before the findings, if the PR description has no decisions/rationale section, say so and
end the review with **Questions for the author**: each new type, file, parameter or flag
whose purpose the diff does not explain, and each ownership/permission/flow assumption it
makes, written as the question a teammate would ask ("Why does the router pass X when the
details call already returns it?", "Can this link open someone else's record?"). Questions
are not findings and do not change the verdict, but an unanswered one on a public API or an
ownership decision is a category-20 finding.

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
