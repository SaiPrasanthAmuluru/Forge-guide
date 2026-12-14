# Re-reviews, rebases and earlier threads

Read when the PR was reviewed before (`scripts/pr-since-review.sh` gives a lastReviewed sha).

- **Incremental review.** Every review's first line is
  `Reviewed: <base>..<head> | Pass: <independent | author> | Mode: <mode> | Coverage: ...`.
  If a previous review of this
  PR (pasted by the person or found in its comments) names an earlier head `X`, review
  only `git diff X..<head>` restricted to the files `diff-scope.sh` lists, then
  re-confirm each previously open finding against the current code with a targeted read.
  Prior findings still open stay in the findings list and in the verdict arithmetic. If
  `main` was merged in since `X`, changes that arrived via that merge are not reviewed -
  say so in the Coverage line. `scripts/pr-since-review.sh` gives `X` and `rebased`. No
  prior review: full review. Rebased: `git-safe.sh range-diff <merge-base X newbase>..X
  <newbase>..<head>`; review only new or changed patches (`!`, `>`), else a full review.
  For each open thread, draft a reply under `## Earlier threads` ending `Suggested status:
  resolve | keep open`; a human posts and resolves it, never you.
