# Review prompt

Review the diff like the engineer who will be paged when it breaks. Read-only: change nothing. Read the README and every changed file.
Look for crashes, wrong results, freezes, lost or leaked data, callers it breaks, and code in the wrong place. Check each finding
in the code before you report it. Skip style.

Answer with one line per finding, worst first: `[HIGH | MEDIUM | LOW] path:line - what goes wrong, and when. Fix: ...`
End with `Verdict: Request changes` or `Verdict: Approve`.
