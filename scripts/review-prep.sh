#!/usr/bin/env bash
# review-prep.sh - everything a review needs before the first model read, in ONE command.
# It resolves the target, then runs the triage, reuse scan and playbook lookup (the impact scan only with FORGE_IMPACT=1) at the
# same time and prints one report. One command means one permission prompt and one tool round
# trip instead of six or more, which is where most of a review's waiting time goes.
# Changes nothing in the project (pr-range.sh may fetch the PR into private refs under refs/forge/).
# It writes the review's stamp (HIGH file list, changed files, head) under <state>/logs/.review/,
# which verdict-check.sh reads instead of trusting the numbers in the review.
#
# Usage: scripts/review-prep.sh <PR number | PR URL | source-branch [target] | base..head>
#        scripts/review-prep.sh --local        # uncommitted work (staged, unstaged, new files)
#        scripts/review-prep.sh --unpushed     # commits not on the upstream branch yet
#        add --diff to append the READ files' diffs (one report instead of a read per file)
# Output sections: TARGET, TRIAGE (diff-scope), IMPACT, REUSE, PLAYBOOK (the entries that match
# the change, with the text of the best ones and of those every review loads), FOLDER RULES (AGENTS.md
# or CLAUDE.md in a touched folder), NEW TESTS TO CHECK (in no target or test plan) when there are any, TIMINGS, and DIFF with --diff.
# A playbook stack is offered when one of its name parts equals the extension of a changed file.
# Skip checks for a PR number or URL (GitHub via gh, Azure DevOps via az), before any scan:
#   draft PR -> SKIP; target branch matching $FORGE_RESTRICTED_TARGETS (space-separated globs,
#   e.g. "release/* hotfix/*"; empty by default) -> SKIP; the PR's author is the signed-in user ->
#   SELF REVIEW, the verdict may not be Approve. --force reviews anyway. A check that cannot run
#   says so and the review goes on.
# Bash 3.2 / BSD safe.
set -u
force=0; withdiff=0; args=()
for a in "$@"; do case "$a" in --force) force=1 ;; --diff) withdiff=1 ;; *) args+=("$a") ;; esac; done
set -- ${args[@]+"${args[@]}"}
[ "$#" -ge 1 ] || { sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "Run this inside the project's git checkout." >&2; exit 1; }
sdir="$here"   # _state.sh sets "here" to the toolkit root
# shellcheck source=scripts/_state.sh
. "$sdir/_state.sh"
# shellcheck source=scripts/_review_state.sh
. "$sdir/_review_state.sh"
here="$sdir"
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
now() { date +%s; }
# Review cost is mostly reading. Cap the lines read in full; HIGH-risk files are always kept and the
# rest are named under NOT REACHED. FORGE_READ_BUDGET=0 removes the cap.
BUDGET="${FORGE_READ_BUDGET:-1500}"
# The impact scan rarely finds anything a review needs (generic names match too much), so it is off by default.
# FORGE_IMPACT=1 turns it on; impact.sh --symbols <names> stays available for a declaration you changed.
IMPACT="${FORGE_IMPACT:-0}"

mode=range; label=""; base=""; head=""; prn=""
case "$1" in
  --local) mode=local; label="uncommitted changes" ;;
  --unpushed)
    up="$(git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)"
    [ -n "$up" ] || { echo "no upstream branch set; use base..head instead" >&2; exit 2; }
    base="$up"; head="HEAD"; label="unpushed commits ($up..HEAD)" ;;
  *..*) base="${1%%..*}"; head="${1#*..}"; label="range $1" ;;
  *)
    prn="$(printf '%s' "$1" | sed -nE 's#^([0-9]+)$#\1#p; s#.*/(pull|pullrequest)/([0-9]+).*#\2#p' | head -n 1)"
    if [ -n "$prn" ]; then
      info=""; me=""
      case "$(git remote get-url origin 2>/dev/null)" in
        *dev.azure.com*|*visualstudio.com*)
          command -v az >/dev/null 2>&1 && info="$(az repos pr show --id "$prn" --query "[isDraft, targetRefName, createdBy.uniqueName]" -o tsv 2>/dev/null | tr '\n' '\t')"
          command -v az >/dev/null 2>&1 && me="$(az account show --query user.name -o tsv 2>/dev/null)" ;;
        *)
          command -v gh >/dev/null 2>&1 && info="$(gh pr view "$prn" --json isDraft,baseRefName,author --jq '[.isDraft, .baseRefName, .author.login] | @tsv' 2>/dev/null)"
          command -v gh >/dev/null 2>&1 && me="$(gh api user --jq .login 2>/dev/null)" ;;
      esac
      if [ -z "$info" ]; then echo "skip checks: not run (no gh/az, or the PR could not be read)"
      else
        draft="$(printf '%s' "$info" | cut -f1 | tr 'A-Z' 'a-z')"; tgt="$(printf '%s' "$info" | cut -f2)"; tgt="${tgt#refs/heads/}"
        author="$(printf '%s' "$info" | cut -f3)"
        if [ "$force" = 0 ] && [ "$draft" = true ]; then echo "SKIP: PR $prn is a draft (--force to review it anyway)"; exit 0; fi
        set -f  # the patterns are branch globs, not file names in this checkout
        for pat in ${FORGE_RESTRICTED_TARGETS:-}; do
          # shellcheck disable=SC2254
          case "$tgt" in $pat) [ "$force" = 0 ] && { echo "SKIP: PR $prn targets $tgt, a restricted branch ($pat; --force to review it anyway)"; exit 0; } ;; esac
        done
        set +f
        if [ -n "$me" ] && [ "$(printf '%s' "$author" | tr 'A-Z' 'a-z')" = "$(printf '%s' "$me" | tr 'A-Z' 'a-z')" ]; then
          echo "SELF REVIEW: you opened PR $prn. Write Pass: author; the verdict may not be Approve."
        fi
      fi
    fi
    # no access to the PR: say so and stop here, before any scan or playbook text is printed
    "$here/pr-range.sh" "$@" > "$TD/range.txt" 2>&1 || { rc=$?; cat "$TD/range.txt" >&2; [ "$rc" = 4 ] && exit 4; exit 1; }
    grep '^warning: could not fetch' "$TD/range.txt"
    base="$(awk '$1=="base"{print $2; exit}' "$TD/range.txt")"; head="$(awk '$1=="head"{print $2; exit}' "$TD/range.txt")"
    [ -n "$base" ] && [ -n "$head" ] || { cat "$TD/range.txt" >&2; echo "could not read base and head from pr-range.sh" >&2; exit 1; }
    label="$(awk 'NR==1' "$TD/range.txt" | sed 's/^== //; s/ ==$//')" ;;
esac

# Run the independent read-only steps at the same time; each records its own duration.
run() { # name command...
  n="$1"; shift
  ( s="$(now)"; "$@" > "$TD/$n.out" 2>&1; echo "$(( $(now) - s ))" > "$TD/$n.sec" ) &
}
if [ "$mode" = local ]; then hk="local-$(review_key HEAD)"; bk="$(review_key HEAD)"; else hk="$(review_key "$head")"; bk="$(review_key "$base")"; fi
review_begin "$hk" 2>/dev/null || true
start="$(now)"
if [ "$mode" = local ]; then
  run triage "$here/diff-scope.sh" --local --budget "$BUDGET"
  [ "$IMPACT" = 1 ] && run impact "$here/impact.sh" HEAD
  run reuse  "$here/reuse-scan.sh" HEAD
  git diff --name-only HEAD > "$TD/files.txt" 2>/dev/null; git ls-files --others --exclude-standard >> "$TD/files.txt" 2>/dev/null
else
  run triage "$here/diff-scope.sh" "$base" "$head" --budget "$BUDGET"
  [ "$IMPACT" = 1 ] && run impact "$here/impact.sh" "$base" "$head"
  run reuse  "$here/reuse-scan.sh" "$base" "$head"
  git diff --name-only "$base...$head" > "$TD/files.txt" 2>/dev/null
fi
wait

# Offer the playbook stacks whose name has a part equal to a changed file's extension.
sed -n 's/.*\.\([A-Za-z0-9]*\)$/\1/p' "$TD/files.txt" | tr '[:upper:]' '[:lower:]' | sort -u > "$TD/exts.txt"
: > "$TD/stacks.txt"
for pb in "$here"/../playbooks/*.md; do
  s="$(basename "$pb" .md)"; [ "$s" = "_template" ] && continue
  for part in $(printf '%s' "$s" | tr '-' ' '); do
    if grep -qx "$part" "$TD/exts.txt" 2>/dev/null; then echo "$s" >> "$TD/stacks.txt"; break; fi
  done
done

echo "== review-prep: $label =="
[ "$mode" = local ] || echo "base $base   head $head   header: Reviewed: $(git rev-parse --short=12 "$base")..$(git rev-parse --short=12 "$head") | Pass: ... | Mode: ... | Coverage: ... | Built: no | Tests run: no"
[ "$mode" = local ] && echo "header: Reviewed: local changes on $(git rev-parse --abbrev-ref HEAD) @ $(git rev-parse --short=12 HEAD) (uncommitted) | Pass: ... | Mode: ... | Coverage: ... | Built: no | Tests run: no"
echo "(Built and Tests run: write yes only for what you ran on this change yourself.)"
echo
echo "-- TRIAGE (diff-scope) --"; cat "$TD/triage.out"
echo; echo "-- IMPACT --"; if [ "$IMPACT" = 1 ]; then cat "$TD/impact.out"; else echo "off (FORGE_IMPACT=1 to run). For a declaration the change removes or renames, run impact.sh --symbols <names>."; fi
echo; echo "-- REUSE --"; cat "$TD/reuse.out"
echo; echo "-- PLAYBOOK --"
# The task words for playbook.sh suggest: changed paths plus the commonest identifiers on added lines.
if [ -s "$TD/stacks.txt" ]; then
  if [ "$mode" = local ]; then
    { git diff -U0 --no-color HEAD; git ls-files -z --others --exclude-standard | while IFS= read -r -d '' f; do
        grep -Iq . "$f" 2>/dev/null && sed 's/^/+/' "$f"; done; } > "$TD/added.diff" 2>/dev/null
  else git diff -U0 --no-color "$base...$head" > "$TD/added.diff" 2>/dev/null; fi
  words="$( { tr '/._-' '    ' < "$TD/files.txt"; grep '^+[^+]' "$TD/added.diff" | head -n 400 | tr -c 'A-Za-z0-9_\n' ' ' | tr ' ' '\n'; } \
    | grep -E '^[A-Za-z][A-Za-z0-9_]{3,}$' | sort | uniq -c | sort -rn | head -n 60 | awk '{ printf "%s ", $2 }')"
  while IFS= read -r s; do
    echo "stack: $s - entries that match this change (full list: $here/playbook.sh index $s; text: $here/playbook.sh show <ID>)"
    "$here/playbook.sh" suggest "$words" "$s" 2>/dev/null | tee "$TD/sug"
    # the text of the entries every review needs and of the three best matches, so none is a separate step
    ids="$( { "$here/playbook.sh" always "$s"; grep -oE '^[A-Z]+-[0-9]+' "$TD/sug" | head -n 3; } | awk '!seen[$0]++' | tr '\n' ' ')"
    # shellcheck disable=SC2086
    if [ -n "${ids// /}" ]; then echo; echo "loaded entries: $ids"; echo; "$here/playbook.sh" show $ids -s "$s"; fi
  done < "$TD/stacks.txt"
else
  echo "no playbook matches the changed files; skip playbooks."
fi
# Added test files that no target compiles: the stack probes know the project format.
if [ "$mode" = local ]; then { git diff --name-only --diff-filter=A HEAD; git ls-files --others --exclude-standard; } > "$TD/added.txt" 2>/dev/null
else git diff --name-only --diff-filter=A "$base...$head" > "$TD/added.txt" 2>/dev/null; fi
top="$(git rev-parse --show-toplevel)"
while IFS= read -r s; do
  for pr in "$here"/probes/*.sh; do   # probes/<name>.sh serves the stacks that carry its name
    case "-$s-" in *"-$(basename "$pr" .sh)-"*) ( cd "$top" && bash "$pr" --new-tests "$TD/added.txt" ) ;; esac; done
done < "$TD/stacks.txt" > "$TD/newtests.txt" 2>/dev/null
if [ -s "$TD/newtests.txt" ]; then
  echo; echo "-- NEW TESTS TO CHECK (project files read from the checkout) --"; cat "$TD/newtests.txt"
fi
# Rules written for one folder, taken from the base so a change cannot rewrite the rules it is reviewed by.
rules_rev="$base"; [ "$mode" = local ] && rules_rev=HEAD
sed 's#/[^/]*$##' "$TD/files.txt" | awk 'NF { n = split($0, p, "/"); d = ""; for (i = 1; i <= n; i++) { d = d (i > 1 ? "/" : "") p[i]; print d } }' | sort -u > "$TD/dirs.txt"
: > "$TD/rules.txt"
git ls-tree -r --name-only "$rules_rev" 2>/dev/null | grep -E '/(AGENTS|CLAUDE)\.md$' | while IFS= read -r rf; do   # forge-allow: file names
  grep -qxF -e "${rf%/*}" "$TD/dirs.txt" && printf '%s\n' "$rf"; done > "$TD/rules.txt"
if [ -s "$TD/rules.txt" ]; then
  echo; echo "-- FOLDER RULES (as of the base; apply each to the files under its folder) --"
  head -n 5 "$TD/rules.txt" | while IFS= read -r rf; do echo "$rf:"; git show "$rules_rev:$rf" 2>/dev/null | head -n 60 | head -c 4000 | sed 's/^/  /'; echo; done
  [ "$(wc -l < "$TD/rules.txt")" -le 5 ] || { echo "more, not printed:"; tail -n +6 "$TD/rules.txt" | sed 's/^/  /'; }
fi
# HIGH and MEDIUM findings of earlier saved reviews on the files this change touches
for rv in "$state"/specs/*/review.md "$state"/resume/*.review.md; do
  [ -f "$rv" ] || continue
  grep -E '\[(CRITICAL|HIGH|MEDIUM)\]' "$rv" | grep -vi 'waiver: *W-' | grep -F -f "$TD/files.txt" | cut -c1-200 | sed "s#^#$(basename "$(dirname "$rv")")/$(basename "$rv"): #"
done | head -n 8 > "$TD/earlier.txt"
if [ -s "$TD/files.txt" ] && [ -s "$TD/earlier.txt" ]; then
  echo; echo "-- EARLIER FINDINGS ON THESE FILES (from saved reviews; say for each whether it is fixed) --"; cat "$TD/earlier.txt"
fi
echo; echo "-- TIMINGS (seconds; scans ran at the same time, total $(( $(now) - start ))) --"
for n in triage impact reuse; do printf '%s %s  ' "$n" "$(cat "$TD/$n.sec" 2>/dev/null || echo ?)"; done; echo
echo
# The stamp: what the triage listed, so the review's own counts can be checked against it.
high_files "$TD/triage.out" > "$TD/high.txt"
: > "$TD/shown.txt"
if [ "$withdiff" = 1 ]; then
  # READ rows end in "tok  <path>"; HIGH files come first in triage order.
  awk '/^-- READ/ { r = 1; next } /^-- / || /^READ total/ { r = 0 } r && /tok  / { l = $0; sub(/.*tok  /, "", l); sub(/  \[removal only.*$/, "", l); print l }' "$TD/triage.out" > "$TD/read.txt"
  # The READ files are already within the read budget (changed lines); allow 2x for context lines
  # and about 100 bytes a line, so the report stays near what the triage planned to read.
  cap=$(( BUDGET > 0 ? BUDGET * 2 : 100000 )); capb=$(( BUDGET > 0 ? BUDGET * 100 : 10000000 ))
  echo; echo "-- DIFF (READ files, triage order; at most $cap lines or $capb bytes) --"
  : > "$TD/diff.out"
  while IFS= read -r f; do
    {
      if [ "$mode" = local ]; then
        if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then git diff -U3 --no-color HEAD -- "$f"
        elif grep -Iq . "$f" 2>/dev/null; then printf 'new file: %s\n' "$f"; sed 's/^/+/' "$f"
        else printf 'new file: %s (binary or empty, not shown)\n' "$f"; fi
      else git diff -U3 --no-color "$base...$head" -- "$f"; fi
    } >> "$TD/diff.out" 2>/dev/null
    # printed in full only when its last line is inside both caps
    [ "$(wc -l < "$TD/diff.out")" -le "$cap" ] && [ "$(wc -c < "$TD/diff.out")" -le "$capb" ] && printf '%s\n' "$f" >> "$TD/shown.txt"
  done < "$TD/read.txt"
  n="$(wc -l < "$TD/diff.out" | tr -d ' ')"; b="$(wc -c < "$TD/diff.out" | tr -d ' ')"
  head -n "$cap" "$TD/diff.out" | head -c "$capb"
  { [ "$n" -le "$cap" ] && [ "$b" -le "$capb" ]; } || { echo; echo "(diff cut at $cap lines / $capb bytes of $n lines / $b bytes: read the rest with git-safe.sh diff, naming the files)"; }
  echo
  echo "Next: walk the categories over the DIFF above, then confirm candidates from IMPACT and REUSE with targeted reads. Name what is under NOT REACHED in the review. Do not re-run these scripts."
else
  echo "Next: read the diff of the READ files in the TRIAGE order (batches of several files per git diff call, not whole files), then confirm candidates from IMPACT and REUSE. Name what is under NOT REACHED in the review. Do not re-run these scripts."
fi
if [ "$mode" = local ]; then ( cd "$top" && review_blobs "$TD/files.txt" )
elif [ -n "$prn" ]; then printf 'pr\t%s\n' "$prn"
else case "$1" in *..*|--unpushed) review_watch "$head" ;; *) review_watch "$1" ;; esac; fi > "$TD/more.txt"
write_stamp "$hk" "$bk" "$TD/high.txt" "$TD/files.txt" "$TD/shown.txt" "$TD/more.txt" || echo "review-prep: could not write the review stamp; verdict-check will not accept a pass" >&2
