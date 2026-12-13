#!/usr/bin/env bash
# pr-since-review.sh - what changed on a pull request since Forge last reviewed it.
# The last reviewed commit comes from Forge's own `<!-- forge-review sha=<sha> -->` marker (the
# newest summary comment or thread that has one), never from a person's comment.
#
# Usage (inside the clone): pr-since-review.sh <PR-number> [--repo owner/repo]
# Prints JSON:
#   head               the PR's current head commit
#   lastReviewed       sha from the newest marker, or null (never reviewed: do a full review)
#   changed            head differs from lastReviewed
#   rebased            lastReviewed is not an ancestor of head (history rewritten: use
#                      git range-diff, see review/review-prompt.md), null when it cannot be told
#   changedFilesSince  files changed between lastReviewed and head (empty when rebased or unknown)
#   myOpenThreads      Forge's own finding threads (`forge-review:finding id=`) not yet resolved:
#                      [{id, path, line}]
# GitHub needs `gh`; Azure DevOps uses the same token as pr-threads.sh. Commits are fetched into
# refs/forge/since/ only; the working tree is not touched. Needs jq. Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
[ "$#" -ge 1 ] || { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
pr="$1"; shift; repo=""
case "$pr" in ''|*[!0-9]*) echo "PR number expected" >&2; exit 2 ;; esac
while [ $# -gt 0 ]; do case "$1" in --repo) repo="${2:-}"; shift 2 ;; *) echo "unknown option $1" >&2; exit 2 ;; esac; done
command -v jq >/dev/null 2>&1 || { echo "needs jq" >&2; exit 2; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "Run this inside the project's git checkout." >&2; exit 2; }
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
url="$(git remote get-url origin 2>/dev/null || true)"
kind=github; case "$url" in *dev.azure.com*|*visualstudio.com*) kind=azure ;; esac
: > "$TD/markers"; : > "$TD/threads"   # threads: id<TAB>path<TAB>line

if [ "$kind" = github ]; then
  command -v gh >/dev/null 2>&1 || { echo "needs gh" >&2; exit 2; }
  [ -n "$repo" ] || repo="$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)"
  [ -n "$repo" ] || { echo "cannot tell the repository; pass --repo owner/repo" >&2; exit 2; }
  head="$(gh pr view "$pr" --repo "$repo" --json headRefOid -q .headRefOid 2>"$TD/err")" || { echo "cannot read PR $pr: $(head -c 200 "$TD/err")" >&2; exit 4; }
  gh api "repos/$repo/issues/$pr/comments" --paginate --jq '.[] | .body' > "$TD/markers" 2>/dev/null || true
  gh api graphql --paginate -F owner="${repo%%/*}" -F name="${repo#*/}" -F num="$pr" -f query='
    query($owner:String!,$name:String!,$num:Int!,$endCursor:String){repository(owner:$owner,name:$name){
      pullRequest(number:$num){reviewThreads(first:100,after:$endCursor){pageInfo{hasNextPage endCursor}
        nodes{isResolved path line comments(first:1){nodes{body}}}}}}}' \
    --jq '.data.repository.pullRequest.reviewThreads.nodes[] | select(.isResolved|not)
          | (.comments.nodes[0].body // "") as $b | select($b|test("forge-review:finding id="))
          | [($b|capture("forge-review:finding id=(?<i>[0-9a-z]+)").i), .path, ((.line // 0)|tostring)] | @tsv' \
    > "$TD/threads" 2>"$TD/err" || { echo "cannot read review threads: $(head -c 200 "$TD/err")" >&2; exit 4; }
  git fetch -q origin "+refs/pull/$pr/head:refs/forge/since/$pr" 2>/dev/null || true
else
  ident="$(FORGE_THREADS_PARSE_ONLY=1 "$here/scripts/pr-threads.sh" "$pr" 2>&1)" || { echo "$ident" >&2; exit 4; }
  pat="${FORGE_AZURE_PAT:-}"; [ -n "$pat" ] || pat="$(security find-generic-password -s forge-azure-pat -w 2>/dev/null || true)"
  [ -n "$pat" ] || { echo "no token: set FORGE_AZURE_PAT (see pr-threads.sh)" >&2; exit 3; }
  org="${ident%%/*}"; rest="${ident#*/}"; proj="${rest%%/*}"; rname="${rest#*/}"
  enc() { jq -rn --arg s "$1" '$s|@uri'; }
  api="${FORGE_AZURE_API:-https://dev.azure.com/$(enc "$org")}/$(enc "$proj")/_apis/git/repositories/$(enc "$rname")/pullRequests/$pr"
  get() { printf 'user = ":%s"\n' "$pat" | curl -sS --fail -K - -H 'Accept: application/json' "$1?api-version=7.1" -o "$2" 2>"$TD/err"; }
  get "$api" "$TD/pr.json" && get "$api/threads" "$TD/th.json" || { echo "cannot read PR $pr: $(head -c 200 "$TD/err")" >&2; exit 4; }
  head="$(jq -r '.lastMergeSourceCommit.commitId // empty' "$TD/pr.json")"
  jq -r '.value[] | select(.isDeleted|not) | .comments[]? | select(.isDeleted|not) | .content // ""' "$TD/th.json" > "$TD/markers"
  jq -r '.value[] | select(.isDeleted|not) | select((.status // "active") == "active" or .status == "pending")
         | ((.comments[0].content) // "") as $b | select($b|test("forge-review:finding id="))
         | [($b|capture("forge-review:finding id=(?<i>[0-9a-z]+)").i), ((.threadContext.filePath // "")|ltrimstr("/")),
            ((.threadContext.rightFileStart.line // 0)|tostring)] | @tsv' "$TD/th.json" > "$TD/threads"
fi
[ -n "$head" ] || { echo "cannot read the PR head" >&2; exit 4; }
last="$(sed -nE 's/.*<!-- forge-review sha=([0-9a-fA-F]{7,40}) -->.*/\1/p' "$TD/markers" | tail -n 1)"

have() { git cat-file -e "$1^{commit}" 2>/dev/null; }
for c in "$head" ${last:+"$last"}; do have "$c" || git fetch -q origin "$c" 2>/dev/null || true; done
rebased=null; files="[]"
if [ -n "$last" ] && [ "$last" != "$head" ] && have "$last" && have "$head"; then
  if git merge-base --is-ancestor "$last" "$head" 2>/dev/null; then
    rebased=false
    files="$(git diff --name-only "$last" "$head" | jq -R . | jq -s .)"
  else rebased=true; fi
elif [ -n "$last" ] && [ "$last" = "$head" ]; then rebased=false; fi
jq -n --argjson pr "$pr" --arg head "$head" --arg last "$last" --argjson rebased "$rebased" --argjson files "$files" \
  --rawfile th "$TD/threads" '{pr: $pr, head: $head, lastReviewed: (if $last == "" then null else $last end),
   changed: ($last != $head), rebased: $rebased, changedFilesSince: $files,
   myOpenThreads: [$th | split("\n")[] | select(length > 0) | split("\t") | {id: .[0], path: .[1], line: (.[2]|tonumber)}]}'
