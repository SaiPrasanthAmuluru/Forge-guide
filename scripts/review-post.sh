#!/usr/bin/env bash
# review-post.sh - post a finished review on a GitHub pull request the way a reviewer would:
# each finding that points at a changed line becomes a comment on that file and line; the rest
# (summary, verdict, findings not on a changed line, questions) goes in one summary comment.
# Uses only `gh`, awk and bash. Posts nothing else, never approves or requests changes.
#
# Usage: review-post.sh <review.md> <owner/repo> <pr-number> <head-sha> [--dry-run]
#   --dry-run prints what would be posted and posts nothing.
# Findings are read from `### [SEV] Category - path:line` headings and from one-line
# `[SEV] path:line - ...` entries; the lines under an entry, such as `Fix:`, belong to it up to the
# next blank line outside a code block. A path matches a changed file by exact name or by ending.
# A range like path:114-135 is anchored at its first line. Findings end at the
# `<!-- forge:end-findings -->` line, else at the next `#`/`##` heading or the Verdict line, so
# the summary never becomes an inline comment.
# Each inline comment carries `<!-- forge-review:finding id=<hash of file+line+title> -->`; when a
# comment with that id exists it is updated, not posted again, so a retry is safe. Comments this
# token cannot edit (403/404: another author quoted the marker) are skipped; if none is editable a
# new comment is posted. Any other error stops before the summary.
# The PR's current head is read before posting and again before the summary; if it is not
# <head-sha> nothing more is posted and the exit is 3 (review the new head instead).
# Exit: 0 posted, 1 a call failed (stops at the first failure, before the summary), 2 usage,
# 3 head moved. Bash 3.2 / BSD safe.
set -u
[ "$#" -ge 4 ] || { sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
rev="$1"; repo="$2"; pr="$3"; sha="$4"; dry=0; [ "${5:-}" = "--dry-run" ] && dry=1
[ -f "$rev" ] || { echo "no such review file: $rev" >&2; exit 2; }
command -v gh >/dev/null 2>&1 || { echo "gh is not installed" >&2; exit 1; }
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
head_ok() { # $1 = when
  cur="$(gh api "repos/$repo/pulls/$pr" --jq .head.sha 2>"$TD/herr")" || { echo "could not read the PR head ($1): $(head -c 200 "$TD/herr")" >&2; exit 1; }
  [ "$cur" = "$sha" ] || { echo "head moved ($1): the PR is at ${cur:-?}, the review is of $sha; nothing more posted" >&2; exit 3; }
}
head_ok "before posting"

# 1. Changed files and the right-side line numbers GitHub accepts comments on (hunk lines).
gh api "repos/$repo/pulls/$pr/files" --paginate \
  --jq '.[] | "@@FILE " + .filename, (.patch // "")' > "$TD/patches.txt" 2>"$TD/err" \
  || { echo "could not read the PR files: $(cat "$TD/err")" >&2; exit 1; }
awk '
  /^@@FILE /{ file=substr($0,8); print file > "'"$TD"'/files.txt"; next }
  /^@@ /{ s=$0; sub(/^@@ -[0-9,]+ \+/,"",s); sub(/[ ,].*/,"",s); ln=s+0; inh=1; next }
  inh && /^-/ { next }
  inh && /^\\/ { next }
  inh { print file "\t" ln > "'"$TD"'/lines.txt"; ln++ }
' "$TD/patches.txt"
: >> "$TD/files.txt"; : >> "$TD/lines.txt"

# 2. Split the review into findings: n.meta (sev, path, line, first, last) and the line ranges.
awk -v out="$TD" '
  function flush(  ) { if (n>0 && !closed) { print first "\t" (atend ? NR : NR-1) > (out "/range." n); closed=1 } }
  function loc(s,   m) { if (match(s, /[A-Za-z0-9_.\/+@-]+:[0-9]+/)) { m=substr(s,RSTART,RLENGTH); i=index(m,":"); path=substr(m,1,i-1); line=substr(m,i+1); return 1 } return 0 }
  /^<!-- forge:end-findings -->/ { flush(); ended=1; next }
  ended { next }
  one && !closed && /^[ \t]*```/ { fence=!fence; next }
  one && !closed && fence { next }
  one && !closed && /^[ \t]*$/ { flush(); next }
  /^##? / || /^[*_]*Verdict[*_]*:/ || /^<!-- forge-review-json/ { flush(); next }
  /^### \[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\]/ {
    flush(); sev=$2; gsub(/[\[\]]/,"",sev); rest=$0; sub(/^### \[[A-Z]+\] [^-]*- /,"",rest)
    if (!loc(rest)) { loc($0) }
    n++; closed=0; one=0; first=NR
    t=$0; sub(/^### \[[A-Z]+\] /,"",t); sub(/ - [^ ]*:[0-9].*$/,"",t)
    print sev "\t" path "\t" line "\th\t" t > (out "/meta." n); next }
  /^\[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\] / {
    flush(); sev=$1; gsub(/[\[\]]/,"",sev)
    t=$0; sub(/^\[[A-Z]+\] [^ ]* - /,"",t); sub(/ ->.*$/,"",t)
    if (loc($0)) { n++; print sev "\t" path "\t" line "\to\t" t > (out "/meta." n); closed=0; one=1; fence=0; first=NR }
    next }
  END { atend=1; flush(); print n > (out "/count") }
' "$rev"
total="$(cat "$TD/count" 2>/dev/null || echo 0)"

# 3. Post each finding that lands on a changed line; remember which lines were posted.
#    Comments this script posted before (by finding id) are updated instead of duplicated.
gh api "repos/$repo/pulls/$pr/comments" --paginate \
  --jq '.[] | select(.body | test("forge-review:finding id=")) | "\(.body | capture("forge-review:finding id=(?<i>[0-9a-z]+)").i) \(.id)"' \
  > "$TD/existing.txt" 2>"$TD/err" || { echo "could not read the PR comments: $(cat "$TD/err")" >&2; exit 1; }
posted=0; updated=0; : > "$TD/drop.txt"; : > "$TD/unanch.txt"
i=1
while [ "$i" -le "$total" ]; do
  IFS="$(printf '\t')" read -r sev p ln kind title < "$TD/meta.$i"
  IFS="$(printf '\t')" read -r first last < "$TD/range.$i"
  # resolve the path: exact, else a unique changed file that ends with it
  real="$(awk -v p="$p" '$0==p{print; exit}' "$TD/files.txt")"
  [ -n "$real" ] || real="$(awk -v p="$p" 'length($0)>length(p) && substr($0,length($0)-length(p)) == "/" p {print}' "$TD/files.txt" | awk 'END{ if (NR==1) print last } {last=$0}')"
  if [ -n "$real" ] && grep -qxF "$real	$ln" "$TD/lines.txt"; then
    if [ "$kind" = h ]; then sed -n "$((first+1)),${last}p" "$rev" > "$TD/body.$i"; else sed -n "${first},${last}p" "$rev" | sed '1s/^\[[A-Z]*\] [^ ]* - //' > "$TD/body.$i"; fi
    fid="$(printf '%s\n%s\n%s' "$real" "$ln" "$(printf '%s' "$title" | tr 'A-Z' 'a-z')" | git hash-object --stdin 2>/dev/null | cut -c1-16)"
    [ -n "$fid" ] || fid="$(printf '%s\n%s\n%s' "$real" "$ln" "$title" | cksum | cut -d' ' -f1)"
    { printf '**%s**' "$sev"; [ "$kind" = h ] && sed -n "${first}p" "$rev" | sed 's/^### \[[A-Z]*\] //; s/ - .*//; s/^/ - /'; printf '\n'; cat "$TD/body.$i"
      printf '\n<!-- forge-review:finding id=%s -->\n' "$fid"; } > "$TD/post.$i"
    cids="$(awk -v f="$fid" '$1==f{print $2}' "$TD/existing.txt" | tr '\n' ' ')"
    if [ "$dry" = 1 ]; then
      if [ -n "$cids" ]; then echo "would update comment ${cids%% *} on $real:$ln [$sev]"; else echo "would comment on $real:$ln [$sev]"; fi
      posted=$((posted+1)); echo "$first $last" >> "$TD/drop.txt"; i=$((i+1)); continue
    fi
    # Update the first matching comment this token may edit. 403/404 means not ours (someone quoted
    # the marker): try the next one. Any other error stops, so a flaky call never adds a duplicate.
    done_up=0
    for cid in $cids; do
      if gh api -X PATCH "repos/$repo/pulls/comments/$cid" -f body="$(cat "$TD/post.$i")" >/dev/null 2>"$TD/err.$i"; then done_up=1; break; fi
      grep -qE 'HTTP 40[34]' "$TD/err.$i" || { echo "failed to update $real:$ln: $(head -c 200 "$TD/err.$i"); stopped before the summary, safe to run again" >&2; exit 1; }
    done
    if [ "$done_up" = 1 ]; then
      echo "updated comment on $real:$ln [$sev]"; updated=$((updated+1))
    else
      gh api "repos/$repo/pulls/$pr/comments" -f body="$(cat "$TD/post.$i")" -f commit_id="$sha" -f path="$real" -F line="$ln" -f side=RIGHT >/dev/null 2>"$TD/err.$i" \
        || { echo "failed on $real:$ln: $(head -c 200 "$TD/err.$i"); stopped before the summary, safe to run again" >&2; exit 1; }
      echo "commented on $real:$ln [$sev]"
    fi
    posted=$((posted+1)); echo "$first $last" >> "$TD/drop.txt"
  else
    echo "$sev $p:$ln" >> "$TD/unanch.txt"
  fi
  i=$((i+1))
done

# 4. The summary: the review without the findings that now sit on their lines.
awk -v dropf="$TD/drop.txt" -v np="$posted" '
  BEGIN { while ((getline l < dropf) > 0) { split(l,a," "); for (k=a[1]; k<=a[2]; k++) skip[k]=1 } }
  { if (skip[NR]) { if (!said) { printf "_%d finding(s) are posted as comments on their lines in the diff._\n\n", np; said=1 } ; next } print }
' "$rev" > "$TD/summary.md"
printf '\n<!-- forge-review sha=%s -->\n' "$sha" >> "$TD/summary.md"
if [ "$dry" = 1 ]; then echo "---- summary comment ----"; cat "$TD/summary.md"; echo "---- not on a changed line (kept in summary): $(wc -l < "$TD/unanch.txt" | tr -d ' ') ----"; cat "$TD/unanch.txt"; exit 0; fi
head_ok "before the summary"
gh pr comment "$pr" --repo "$repo" --body-file "$TD/summary.md" >/dev/null || { echo "summary post failed" >&2; exit 1; }
echo "posted $((posted-updated)) new and $updated updated inline comment(s) and 1 summary"
