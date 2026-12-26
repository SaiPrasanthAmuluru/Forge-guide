#!/usr/bin/env bash
# verify-spec.sh - the gate before a spec is marked done.
#
# Checks verification.md and spec.md, and runs the mechanical checks itself instead of trusting
# what was typed:
#   * every criterion checked, none marked FAIL (result fields only, not headings or prose)
#   * no template placeholders left in spec.md, no open [NEEDS CLARIFICATION] question
#   * scripts/final-check.sh run now on the change (committed since <base>, plus uncommitted work)
#   * the independent pass: verification.md's "verdict:" field must match the saved review
#     (<spec>/review.md, or the path in a "review:" field) and scripts/verdict-check.sh must pass
#     on it. "skipped: fast" counts only when the effective Mode is fast.
# On success it writes <spec>/.verify-stamp (head, hash of the uncommitted diff, results).
#
# Usage: scripts/verify-spec.sh <spec-dir> [--base <rev>]
#   --base  where the change starts; default the merge-base with origin/HEAD, main or master.
# Effective Mode: the "Mode:" line of the project's AGENTS.md (else the toolkit's), lowered to
# diff-scope.sh's suggestion for base...HEAD, and strict when it lists a HIGH-risk file - the
# same rule as memory/workflow-spec.md "After writing code" step 4.
# Run it inside the project's git checkout. Bash 3.2 / BSD safe.

set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SPEC_DIR=""; base=""
while [ $# -gt 0 ]; do
  case "$1" in
    --base) base="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) SPEC_DIR="$1"; shift ;;
  esac
done
[ -n "$SPEC_DIR" ] || { echo "Usage: verify-spec.sh specs/00X-feature-name/ [--base <rev>]" >&2; exit 2; }
SPEC_DIR="${SPEC_DIR%/}"
VF="$SPEC_DIR/verification.md"; SF="$SPEC_DIR/spec.md"
if [ ! -f "$VF" ]; then
  echo "No verification.md found at $VF"
  echo "Copy specs/template/verification.md into $SPEC_DIR first."
  exit 1
fi
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
problems=0
say() { echo "  $*"; problems=1; }

# A result field: "final-check: x" / "verdict: x" at the start of a line or after a list checkbox.
field() { sed -nE "s/^[[:space:]]*(- \[[ xX]\][[:space:]]+)?$1:[[:space:]]*(.*)$/\\2/p" "$VF" | sed -E 's/[[:space:]]+$//' | head -n 1; }

TOTAL=$(grep -cE '^[[:space:]]*- \[' "$VF" || true)
UNCHECKED=$(grep -cE '^[[:space:]]*- \[ \]' "$VF" || true)
# FAIL counts only as a result on a criterion line ("- PASS", "- FAIL"), never the PASS/FAIL placeholder.
FAILS=$(grep -E '^[[:space:]]*- \[' "$VF" | sed 's#PASS/FAIL##g' | grep -cE '(^|[^A-Za-z])FAIL([^A-Za-z]|$)' || true)

echo "== verify-spec: $SPEC_DIR =="
echo "  Total criteria/items: $TOTAL"
echo "  Unchecked:            $UNCHECKED"
echo "  Marked FAIL:          $FAILS"
[ "$UNCHECKED" -gt 0 ] && problems=1
[ "$FAILS" -gt 0 ] && problems=1

if [ -f "$SF" ]; then
  grep -q 'Map consulted:\*\* <' "$SF" && say "spec.md: 'Map consulted' is still the template placeholder - read context/base-snapshot.md
  (build it with skills/build-context.md if missing) and record which rows were used."
  grep -Eq '(Impact|Reuse) scan:\*\* <' "$SF" && say "spec.md: 'Impact scan' and/or 'Reuse scan' is still the template placeholder - run
  scripts/impact.sh and scripts/reuse-scan.sh and record what they showed (or 'n/a - <reason>')."
  grep -q '^<high | medium | low' "$SF" && say "spec.md: 'Context confidence' is still the template placeholder - state high/medium/low,
  what was read, and what was not verified."
  # Open questions are table rows or list items; prose that mentions the marker does not count.
  nc="$(grep -nE '^[[:space:]]*(\||[-*] |[0-9]+\. ).*\[NEEDS CLARIFICATION\]' "$SF" | cut -c1-110)"
  [ -n "$nc" ] && say "spec.md: unresolved [NEEDS CLARIFICATION] - answer it, then remove the marker:
$(printf '%s\n' "$nc" | sed 's/^/    /')"
fi

# ---- the change: base and effective Mode
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "  Run this inside the project's git checkout." >&2; exit 2; }
ROOT="$(git rev-parse --show-toplevel)"
if [ -z "$base" ]; then
  for r in origin/HEAD main master; do
    if git rev-parse -q --verify "$r^{commit}" >/dev/null 2>&1; then base="$(git merge-base HEAD "$r" 2>/dev/null || true)"; [ -n "$base" ] && break; fi
  done
fi
mode_of() { sed -nE 's/^Mode:[[:space:]]*(strict|standard|fast).*/\1/p' "$1" 2>/dev/null | head -n 1; }
mode="$(mode_of "$ROOT/AGENTS.md")"; [ -n "$mode" ] || mode="$(mode_of "$here/AGENTS.md")"; [ -n "$mode" ] || mode=strict
rank() { case "$1" in fast) echo 1 ;; standard) echo 2 ;; *) echo 3 ;; esac; }
if [ -n "$base" ]; then
  ds="$(cd "$ROOT" && "$here/scripts/diff-scope.sh" "$base" HEAD 2>/dev/null)"
  sug="$(printf '%s\n' "$ds" | sed -nE 's/^suggested mode: (strict|standard|fast).*/\1/p' | head -n 1)"
  if [ -n "$sug" ] && [ "$(rank "$sug")" -lt "$(rank "$mode")" ]; then mode="$sug"; fi
  printf '%s\n' "$ds" | grep -qE '^HIGH +\+[0-9]' && mode=strict   # AGENTS.md: any HIGH-risk file makes it strict
fi
echo "  Effective mode:       $mode${base:+   (base $(git rev-parse --short "$base"))}"

# ---- final-check, run now
fc="clean"; fcout=""
run_fc() {
  out="$(cd "$ROOT" && "$here/scripts/final-check.sh" "$@" 2>&1)"; rc=$?
  fcout="$fcout$out
"
  case "$rc" in 0) ;; 3) [ "$fc" = clean ] && fc="spell check not run" ;; *) fc="findings" ;; esac
}
[ -n "$base" ] && run_fc "$base" HEAD
[ -n "$(git status --porcelain --untracked-files=normal 2>/dev/null)" ] && run_fc --local
if [ -z "$base" ] && [ -z "$(git status --porcelain 2>/dev/null)" ]; then
  fc="not run"; say "final-check: no base found and nothing uncommitted - pass --base <rev> so the change can be checked."
fi
case "$fc" in
  clean) echo "  final-check:          clean (run now)" ;;
  "not run") ;;
  *) say "final-check: $fc - fix what it prints (a run without the spell check is not a pass):"
     printf '%s' "$fcout" | grep -vE '^(==|added lines checked|$)' | head -20 | sed 's/^/    /' ;;
esac

# ---- tasks.md: files, dependencies and done-checks (when it uses the task-line format)
if grep -qE '^[[:space:]]*- \[[ xX]\][[:space:]]+\*\*T[0-9]+\*\*.* \| files:' "$SPEC_DIR/tasks.md" 2>/dev/null; then
  sd_abs="$(cd "$SPEC_DIR" && pwd)"; tout="$(cd "$ROOT" && "$here/scripts/tasks-check.sh" "$sd_abs" ${base:+--base "$base"} 2>&1)" \
    && echo "  tasks.md:             ok" \
    || { say "tasks.md: tasks-check found problems:"; printf '%s\n' "$tout" | grep 'PROBLEM' | sed 's/^ */    /'; }
fi

# ---- independent pass
verdict="$(field verdict)"; skipped="$(field skipped)"
case "$verdict" in '<'*) verdict="" ;; esac
rv="$(field review)"; review=""
if [ -n "$rv" ]; then
  for c in "$SPEC_DIR/$rv" "$ROOT/$rv" "$rv"; do [ -f "$c" ] && { review="$c"; break; }; done
  [ -n "$review" ] || say "verification.md: review: $rv - file not found."
elif [ -f "$SPEC_DIR/review.md" ]; then review="$SPEC_DIR/review.md"; fi
vc="none"
if [ -n "$verdict" ]; then
  if [ -z "$review" ]; then
    say "verification.md: 'verdict: $verdict' but no saved review - save the reviewer's output as $SPEC_DIR/review.md
  (or name it in a 'review:' field) so verdict-check.sh can confirm it."
  else
    # The review must say it is independent and be of the current HEAD (or of uncommitted work).
    hdr="$(awk 'NF{print; exit}' "$review")"
    case "$hdr" in
      "Reviewed: "*"| Pass: independent"*) ;;
      *) say "$review does not start with a 'Reviewed: <base>..<head> | Pass: independent' header - an author
  pass or a hand-written file is not the independent pass." ;;
    esac
    # Committed range "<base>..<head>": head must be HEAD. Uncommitted work "local changes on <branch>
    # @ <sha>": sha must be HEAD and the tree must still be dirty. Anything else cannot be matched.
    rh="$(printf '%s' "$hdr" | sed -nE 's/^Reviewed: [^ |]*\.\.\.?([^ |]+).*/\1/p')"
    lh="$(printf '%s' "$hdr" | sed -nE 's/^Reviewed: local changes .*@ *([0-9a-fA-F]{7,40}).*/\1/p')"
    full="$(git rev-parse HEAD)"
    if [ -n "$lh" ]; then
      case "$full" in "$lh"*) [ -n "$(git status --porcelain 2>/dev/null)" ] || say "$review reviews uncommitted work, but nothing is uncommitted now - review the committed change." ;;
        *) say "$review is of local changes @ $lh but HEAD is $(git rev-parse --short HEAD) - review the current change again." ;; esac
    elif [ -n "$rh" ]; then
      rc_="$(git rev-parse -q --verify "$rh^{commit}" 2>/dev/null)"
      [ "$rc_" = "$full" ] || say "$review is of '$rh' but HEAD is $(git rev-parse --short HEAD) - review the current change again."
    else
      say "$review: cannot tell which commit it reviewed - the header needs '<base>..<head>' or 'local changes on <branch> @ <sha>'."
    fi
    rvv="$(sed -nE 's/^[*_[:space:]]*Verdict[*_]*:[*_[:space:]]*([^*_]*).*/\1/p' "$review" | sed -E 's/[[:space:]]+$//' | head -n 1)"
    out="$("$here/scripts/verdict-check.sh" "$review" 2>&1)"; rc=$?
    lv="$(printf '%s' "$verdict" | tr 'A-Z' 'a-z')"; lr="$(printf '%s' "$rvv" | tr 'A-Z' 'a-z')"
    if [ "$rc" != 0 ]; then say "verdict-check on $review failed (exit $rc):"; printf '%s\n' "$out" | head -8 | sed 's/^/    /'
    elif [ "${lr#"$lv"}" = "$lr" ] && [ "${lv#"$lr"}" = "$lv" ]; then say "verification.md says 'verdict: $verdict' but the review says 'Verdict: $rvv'."
    else
      case "$lr" in
        approve*|"no blocking"*) vc="$rvv" ;;
        *) say "independent pass: the review says '$rvv' - fix the findings and run the reviewer again." ;;
      esac
    fi
  fi
elif [ -n "$skipped" ]; then
  case "$skipped" in
    fast*) if [ "$mode" = fast ]; then vc="skipped: fast"
           else say "verification.md: 'skipped: fast' but the effective Mode is $mode - run the independent pass."; fi ;;
    *) say "verification.md: 'skipped: $skipped' is not a valid skip." ;;
  esac
else
  say "verification.md: no independent-pass verdict - run a fresh-context reviewer on the diff, save its output as
  $SPEC_DIR/review.md and record 'verdict: Approve' or 'verdict: No blocking findings'."
fi
[ "$vc" != none ] && echo "  independent pass:     $vc"

if [ "$problems" = 1 ]; then
  echo ""
  echo "NOT VERIFIED - resolve the items above before marking spec.md done."
  exit 1
fi
dh="$(git diff HEAD 2>/dev/null | git hash-object --stdin)"
{ echo "head: $(git rev-parse HEAD)"; echo "uncommitted-diff: $dh"; echo "base: ${base:-none}"; echo "mode: $mode"
  echo "final-check: $fc"; echo "independent: $vc"; echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"; } > "$SPEC_DIR/.verify-stamp"
echo ""
echo "All criteria checked, checks run now are clean. Spec can be marked done. (stamp: $SPEC_DIR/.verify-stamp)"
