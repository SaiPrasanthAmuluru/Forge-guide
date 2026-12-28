#!/usr/bin/env bash
# verdict-check.sh - does a finished review's verdict follow from its own findings?
# The gate is arithmetic (memory/quality-gate.md): any CRITICAL, any HIGH or any un-waived
# MEDIUM means "Request changes"; an author pass never approves. Reviews have come out softer
# than that ("Approve with comments" beside an open HIGH), so this checks the draft mechanically.
#
# Usage: scripts/verdict-check.sh <review.md|-> [--json FILE] [--suppressions FILE] [--high N]
#   --json FILE          findings sidecar; default <review>.json beside the review, else the
#                        <!-- forge-review-json {...} --> block inside it. Needs jq.
#   --suppressions FILE  waiver log; default .forge/logs/suppressions.md, else the toolkit's
#                        logs/suppressions.md. On a PR, pass the base branch's copy: the
#                        checkout's own log is written by the PR author.
#   --high N             HIGH files the triage listed, when no stamp can exist; a stamp overrules it
# The stamp review-prep.sh wrote for the header's range (_review_state.sh) says which files are
# HIGH. A pass without one fails, and so does a review whose "HIGH read: N/N" count, or a file named
# after it ("HIGH read: 2/2 (a.c, b.c)"), differs from the stamp. Fewer HIGH files read than listed
# or shown by the files-read log makes the review partial: the header says so, and it
# cannot pass the change. Every doubt written down with doubt.sh must be settled in the review,
# and a playbook id it cites must have been loaded. "Known limit" or "known issue" outside a finding
# fails: it is a finding until the developer accepts it.
# The header must carry a Pass label, and only "Pass: independent" passes a change. A pass is of one
# state of the code: it fails once the branch, pull request or uncommitted files it read have changed.
# "Built: yes" or "Tests run: yes" fails when the log shows no such command; without them the review
# is labelled read-only.
# Markdown findings: "### [SEV] ...", "**[SEV] ...", "- [SEV] ...", "[SEV] path:line - ...", and
# table rows containing "[SEV]". Any other [SEV] token (outside code fences) cannot be counted
# safely, so it fails closed. The verdict is the one "Verdict: <value>" line, with a value of
# Request changes, Approve, Approve with comments, No blocking findings, or No findings from this
# author pass. A waived MEDIUM carries "waiver: W-123" (scripts/waive.sh); the id must be in the
# log with the same file and title and not expired. With a sidecar, its verdict and per-severity
# counts must match the markdown.
# Exit: 0 consistent, 1 the verdict is softer than the findings (or sources disagree),
#       2 cannot check (no or unknown verdict, unparsable finding, unreadable input).
# Bash 3.2 / BSD safe. Read-only.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
f=""; highn=""; json=""; supp=""
[ $# -gt 0 ] || { sed -n '2,31p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
while [ $# -gt 0 ]; do
  case "$1" in
    --high) highn="${2:-}"; shift 2 ;;
    --json) json="${2:-}"; shift 2 ;;
    --suppressions) supp="${2:-}"; shift 2 ;;
    --waived) echo "verdict-check: --waived N was removed; put 'waiver: W-xxx' on each waived finding (scripts/waive.sh)" >&2; exit 2 ;;
    -*) [ "$1" = "-" ] && { f="-"; shift; continue; }; echo "verdict-check: unknown option $1" >&2; exit 2 ;;
    *) f="$1"; shift ;;
  esac
done
[ -n "$f" ] || { echo "verdict-check: give the review file" >&2; exit 2; }
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
if [ "$f" = "-" ]; then cat > "$TD/r"; else cat "$f" > "$TD/r" 2>/dev/null || { echo "cannot read $f" >&2; exit 2; }; fi

# 1. Markdown findings -> md.tsv (sev, file, line, title, waiver); unparsable tokens -> bad.
awk -v out="$TD" '
  function trim(s) { gsub(/^[ \t*#|-]+|[ \t*|]+$/, "", s); return s }
  BEGIN { tok = "\\[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\\]"; n = 0 }
  /^[ \t]*```/ { fence = !fence; next }
  fence { next }
  /<!-- forge-review-json/ { injson = 1 }
  injson { if ($0 ~ /-->/) injson = 0; next }
  /^## / { cur = 0 }
  {
    if (match($0, tok)) {
      sev = substr($0, RSTART + 1, RLENGTH - 2); after = substr($0, RSTART + RLENGTH)
      if ($0 ~ "^#+ +" tok || $0 ~ "^\\*\\*" tok || $0 ~ "^[-*] +(\\*\\*)?" tok || $0 ~ "^" tok " " || $0 ~ "^\\|.*" tok) {
        file = ""; line = ""; title = after
        if (match(after, /[A-Za-z0-9_.\/+@-]+:[0-9]+/)) {
          loc = substr(after, RSTART, RLENGTH); pre = substr(after, 1, RSTART - 1); post = substr(after, RSTART + RLENGTH)
          i = index(loc, ":"); file = substr(loc, 1, i - 1); line = substr(loc, i + 1)
          sub(/[ \t]*(-|\|)?[ \t]*$/, "", pre)
          if (trim(pre) != "") title = pre; else { title = post; sub(/^[ \t]*(-|\|)[ \t]*/, "", title); sub(/[ \t]*->.*$/, "", title) }
        }
        sub(/[ \t]*[Ww]aiver:.*$/, "", title)
        n++; cur = n; S[n] = sev; F[n] = file; L[n] = line; T[n] = trim(title); W[n] = ""
        if (match($0, /[Ww]aiver:\**[ \t]*W-[0-9]+/)) { w = substr($0, RSTART, RLENGTH); sub(/.*W-/, "W-", w); W[n] = w }
      } else { print NR ": " $0 > (out "/bad") }
      next
    }
    if (cur && W[cur] == "" && match($0, /[Ww]aiver:\**[ \t]*W-[0-9]+/)) { w = substr($0, RSTART, RLENGTH); sub(/.*W-/, "W-", w); W[cur] = w }
  }
  END { for (i = 1; i <= n; i++) print S[i] "\t" F[i] "\t" L[i] "\t" T[i] "\t" W[i] > (out "/md.tsv") }
' "$TD/r"
: >> "$TD/md.tsv"
if [ -s "$TD/bad" ]; then
  echo "cannot count a severity token on these lines (use ### [SEV], **[SEV], - [SEV], [SEV] path:line, or a table row):"
  head -5 "$TD/bad"; exit 2
fi

# 2. The verdict: exactly one value, from the allowed list.
canon() { # value -> canonical verdict, or empty
  v="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/\*//g; s/^[ :]*//')"
  case "$v" in
    "request changes"*) echo "Request changes" ;;
    "approve with comments"*) echo "Approve with comments" ;;
    "approve"*) echo "Approve" ;;
    "no blocking findings"*) echo "No blocking findings" ;;
    "no findings from this author pass"*) echo "No findings from this author pass" ;;
  esac
}
awk '/^[ \t]*```/{f=!f; next} f{next} /<!-- forge-review-json/{j=1} j{ if (/-->/) j=0; next }
     /^[ \t]*(\*\*)?[Vv]erdict(\*\*)?[ \t]*:/ { sub(/^[ \t]*(\*\*)?[Vv]erdict(\*\*)?[ \t]*:(\*\*)?/, ""); print }' "$TD/r" > "$TD/verdicts"
: > "$TD/canon"
while IFS= read -r v; do
  c="$(canon "$v")"
  [ -n "$c" ] || { echo "verdict '$v' is not one of: Request changes, Approve, Approve with comments, No blocking findings, No findings from this author pass"; exit 2; }
  echo "$c" >> "$TD/canon"
done < "$TD/verdicts"
nv="$(sort -u "$TD/canon" | grep -c . || true)"
[ "$nv" -gt 0 ] || { echo "no 'Verdict: <value>' line found; cannot check"; exit 2; }
[ "$nv" -eq 1 ] || { echo "MISMATCH: different verdict lines:"; sort -u "$TD/canon"; exit 1; }
stated="$(head -1 "$TD/canon")"

# 3. The sidecar, when there is one: same verdict, same counts per severity.
if [ -z "$json" ] && [ "$f" != "-" ] && [ -f "${f%.*}.json" ] && [ "${f%.*}.json" != "$f" ]; then json="${f%.*}.json"; fi
if [ -n "$json" ]; then cp "$json" "$TD/j" 2>/dev/null || { echo "cannot read $json" >&2; exit 2; }
else awk '/<!-- forge-review-json/{f=1; sub(/.*<!-- forge-review-json/, "")} f{ if (/-->/) { sub(/-->.*/, ""); print; exit } print }' "$TD/r" > "$TD/j"; fi
src="markdown"
if grep -q '[^[:space:]]' "$TD/j" 2>/dev/null; then
  command -v jq >/dev/null 2>&1 || { echo "a findings sidecar is present but jq is not installed; cannot check" >&2; exit 2; }
  jv="$(jq -r '.verdict // ""' "$TD/j" 2>/dev/null)" || { echo "the findings sidecar is not valid JSON" >&2; exit 2; }
  jq -r '.findings[]? | [(.severity|ascii_upcase), (.file // ""), ((.line // "")|tostring), (.title // ""), (.waiver // "")] | @tsv' "$TD/j" > "$TD/js.tsv" 2>/dev/null \
    || { echo "the findings sidecar has no readable findings list" >&2; exit 2; }
  [ "$(canon "$jv")" = "$stated" ] || { echo "MISMATCH: sidecar verdict '$jv' differs from the review's 'Verdict: $stated'"; exit 1; }
  for s in CRITICAL HIGH MEDIUM LOW NIT; do
    a="$(cut -f1 "$TD/md.tsv" | grep -cx "$s" || true)"; b="$(cut -f1 "$TD/js.tsv" | grep -cx "$s" || true)"
    [ "$a" = "$b" ] || { echo "MISMATCH: $s findings: $a in the review text, $b in the sidecar"; exit 1; }
  done
  cp "$TD/js.tsv" "$TD/use.tsv"; src="sidecar"
else
  cp "$TD/md.tsv" "$TD/use.tsv"
fi

# 4. Waivers: MEDIUM only, listed in the log for the same file and title, not expired.
if [ -z "$supp" ]; then if [ -f .forge/logs/suppressions.md ]; then supp=.forge/logs/suppressions.md; else supp="$here/logs/suppressions.md"; fi; fi
today="$(date +%Y-%m-%d)"; waived=0
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }
while IFS="$(printf '\t')" read -r sev file line title wid; do
  [ -n "$wid" ] || continue
  case "$wid" in W-[0-9]*) case "${wid#W-}" in *[!0-9]*) wid="" ;; esac ;; *) wid="" ;; esac
  [ -n "$wid" ] || { echo "waiver id on $file:$line is not of the form W-123 (stays open)"; continue; }
  if [ "$sev" != MEDIUM ]; then echo "waiver $wid ignored: only MEDIUM findings can be waived ($sev $file:$line)"; continue; fi
  row="$(grep -E "^\| *$wid *\|" "$supp" 2>/dev/null | head -1)"
  [ -n "$row" ] || { echo "waiver $wid not found in $supp ($file:$line stays open)"; continue; }
  wfile="$(printf '%s' "$row" | awk -F'|' '{print $3}')"; wtitle="$(printf '%s' "$row" | awk -F'|' '{print $4}')"
  wexp="$(printf '%s' "$row" | awk -F'|' '{print $7}' | tr -d ' ')"
  [ "$(lc "$wfile")" = "$(lc "${file#./}")" ] || { echo "waiver $wid is for$wfile, not $file ($file:$line stays open)"; continue; }
  [ "$(lc "$wtitle")" = "$(lc "$title")" ] || { echo "waiver $wid title '$(lc "$wtitle")' does not match '$title' (stays open)"; continue; }
  if [ -n "$wexp" ] && [ "$wexp" != "-" ] && [ "$wexp" \< "$today" ]; then echo "waiver $wid expired on $wexp ($file:$line stays open)"; continue; fi
  waived=$((waived + 1))
done < "$TD/use.tsv"

cnt() { cut -f1 "$TD/use.tsv" | grep -cx "$1" || true; }
crit="$(cnt CRITICAL)"; high="$(cnt HIGH)"; med="$(cnt MEDIUM)"; low="$(cnt LOW)"; nit="$(cnt NIT)"
med_open=$((med - waived))
author=0; grep -Eq '^Reviewed:.*Pass: *author' "$TD/r" && author=1
labelled=0; grep -Eq '^Reviewed:.*Pass: *(independent|author)' "$TD/r" && labelled=1
if [ $((crit + high + med_open)) -gt 0 ]; then required="Request changes"; else required="a pass (Approve / Approve with comments / No blocking findings)"; fi
echo "findings ($src): CRITICAL $crit, HIGH $high, MEDIUM $med (waived $waived), LOW $low, NIT $nit"
echo "stated:   Verdict: $stated"
echo "required: $required"
case "$stated" in Approve*|"No blocking findings") approves=1 ;; *) approves=0 ;; esac
if [ "$approves" = 1 ] && [ $((crit + high + med_open)) -gt 0 ]; then
  echo "MISMATCH: the verdict passes the change but $((crit + high + med_open)) blocking finding(s) are open."; exit 1
fi
if [ "$approves" = 1 ] && [ "$author" = 1 ]; then
  echo "MISMATCH: an author pass (not independent) never approves."; exit 1
fi
if [ "$labelled" = 0 ]; then
  echo "MISMATCH: the header has no \"Pass: independent\" or \"Pass: author (not independent)\", so nobody can tell who reviewed this."; exit 1
fi
# 5. Coverage, from the stamp of the reviewed range rather than from the review's own words.
# shellcheck source=scripts/_state.sh
. "$here/scripts/_state.sh"
# shellcheck source=scripts/_review_state.sh
. "$here/scripts/_review_state.sh"
hdr="$(awk 'NF { print; exit }' "$TD/r")"; stamp=""; rdir=""
range="$(printf '%s' "$hdr" | sed -nE 's/^Reviewed: *([^ |]+\.\.[^ |]+).*/\1/p')"
lh="$(printf '%s' "$hdr" | sed -nE 's/^Reviewed: local changes .*@ *([0-9a-fA-F]{7,40}).*/\1/p')"
if [ -n "$lh" ]; then
  for d in "$(review_root)/local-$lh"*/; do [ -d "$d" ] || continue; rdir="${d%/}"; stamp="$(find "$rdir" -name 'stamp-*' ! -name '*.tmp' | head -n 1)"; break; done
elif [ -n "$range" ]; then
  rb="${range%%..*}"; rh="${range#*..}"; rh="${rh#.}"
  if rdir="$(review_dir "$rh")"; then
    for s in "$rdir"/stamp-*; do [ -f "$s" ] || continue; case "$s" in *.tmp) continue ;; esac
      review_same "$rb" "${s##*/stamp-}" && { stamp="$s"; break; }; done
  fi
fi
if [ -z "$stamp" ]; then
  if [ "$approves" = 1 ]; then echo "MISMATCH: no review-prep.sh stamp for the range in the header, so nothing shows which HIGH files a pass had to cover; run review-prep.sh on that range first."; exit 1; fi
  echo "note: no review-prep.sh stamp for this range; the HIGH count is the review's own word."
else
  sn="$(awk -F'\t' '$1 == "high_count" { print $2; exit }' "$stamp")"; sn="${sn:-0}"
  if [ -n "$highn" ] && [ "$highn" != "$sn" ]; then echo "MISMATCH: --high $highn, but the triage listed $sn HIGH-risk file(s) for this range."; exit 1; fi
  highn="$sn"
  awk -F'\t' '$1 == "high" { print $2 }' "$stamp" > "$TD/high"
  grep -Eo 'HIGH read: *[0-9]+ */ *[0-9]+ *\(.*' "$TD/r" | tail -n 1 | awk '{ s = substr($0, index($0, "(") + 1); d = 1; o = ""   # up to the matching ")", since a path may contain a pair
    for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c == "(") d++; if (c == ")" && --d == 0) break; o = o c } print o }' | tr ',' '\n' | sed 's/[`*]//g; s/^[[:space:]]*//; s/[[:space:]]*$//; /^$/d' > "$TD/named"
  while IFS= read -r nf; do
    grep -qxF -e "$nf" "$TD/high" || { echo "MISMATCH: '$nf' is named as a HIGH file read, but the triage did not list it."; exit 1; }
  done < "$TD/named" || exit 1
fi
# What was really read: diffs the prep report printed in full, plus the files-read log an adapter
# hook writes. No log line since the stamp means no such hook, and then the claim stays a claim.
if [ -n "$stamp" ]; then
  t0="$(awk -F'\t' '$1 == "time" { print $2; exit }' "$stamp")"; rl="$(review_root)/files-read"
  if [ -f "$rl" ] && awk -F'\t' -v t="${t0:-0}" '$1 >= t { f = 1; exit } END { exit !f }' "$rl"; then
    { awk -F'\t' '$1 == "shown" { print $2 }' "$stamp"; awk -F'\t' -v t="${t0:-0}" '$1 >= t && $3 == "read" { print $4 }' "$rl"; } | sort -u > "$TD/evid"
    if grep -qx '\*' "$TD/evid"; then : > "$TD/unread"; else awk 'FILENAME == ARGV[1] { if ($0 ~ /\/$/) dir[$0] = 1; else e[$0] = 1; next }   # "scripts/" stands for a diff of that folder
      $0 in e { next } { for (d in dir) if (index($0, d) == 1) next; print }' "$TD/evid" "$TD/high" > "$TD/unread"; fi
    logged=$(( sn - $(grep -c . "$TD/unread" || true) ))
  else echo "note: no files-read log for this review, so the files it says it read were not checked."; fi
fi
hr="$(grep -Eo 'HIGH read: *[0-9]+ */ *[0-9]+' "$TD/r" | tail -n 1 | tr -d ' ')"
if [ -n "$hr" ]; then
  hx="$(printf '%s' "$hr" | sed 's/HIGHread://; s#/.*##')"; hy="$(printf '%s' "$hr" | sed 's#.*/##')"
  if [ "$hx" -gt "$hy" ]; then echo "MISMATCH: \"HIGH read: $hx/$hy\" counts more files than there are."; exit 1; fi
  if [ -n "${logged:-}" ] && [ "$hx" -gt "$logged" ]; then
    echo "MISMATCH: the review says $hx HIGH file(s) were read, the log shows $logged. Not read:"; head -n 8 "$TD/unread" | sed 's/^/  /'; exit 1; fi
  if [ "$hx" -lt "$hy" ]; then   # a partial review: it says so, and it never passes the change
    if [ "$approves" = 1 ]; then echo "MISMATCH: only $hx of $hy HIGH-risk files were read, so the review is partial and cannot pass the change; read the rest."; exit 1; fi
    printf '%s' "$hdr" | grep -Eqi 'Coverage: *partial' || { echo "MISMATCH: only $hx of $hy HIGH-risk files were read; write \"Coverage: partial\" with the files not reached."; exit 1; }
  fi
  if [ -n "$highn" ] && [ "$hy" != "$highn" ]; then echo "MISMATCH: the review counts $hy HIGH files, the triage listed $highn."; exit 1; fi
elif [ -n "$highn" ] && [ "$highn" -gt 0 ]; then
  echo "MISMATCH: the triage listed $highn HIGH-risk file(s) but the review has no \"HIGH read: N/$highn\" statement."; exit 1
fi
# 6. Doubts written down with doubt.sh.
# Prep run again on a wider or newer head (one commit contains the other) is the same review: its doubts count too.
: > "$TD/doubts"
if [ -n "$rdir" ]; then
  h1="${rdir##*/}"; h1="${h1#local-}"
  for dd in "$(review_root)"/*/; do dd="${dd%/}"; [ -s "$dd/doubts.md" ] || continue; h2="${dd##*/}"; h2="${h2#local-}"
    if [ "$dd" = "$rdir" ] || { ! [ "$stamp" -nt "$dd" ] && { git merge-base --is-ancestor "$h1" "$h2" || git merge-base --is-ancestor "$h2" "$h1"; } 2>/dev/null; }; then cat "$dd/doubts.md" >> "$TD/doubts"; fi
  done
fi
if [ -s "$TD/doubts" ]; then
  open_d="$(cut -f1 "$TD/doubts" | while IFS= read -r id; do
    awk -v id="$id" '
      function words(s) { return split(s, w_, /[ \t]+/) }
      /^#+ / { sec = (tolower($0) ~ /to verify/) ? "verify" : "" }
      /^[ \t]*\*\*/ && !/\[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\]/ { sec = (tolower($0) ~ /^[ \t]*\*\*to verify/) ? "verify" : "" }
      /\[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\]/ { find = 1 } /^[ \t]*$/ { find = 0 }
      { p = index($0, id); if (!p || substr($0, p + length(id), 1) ~ /[0-9]/) next
        rest = substr($0, p + length(id))
        if (match(tolower(rest), /^[ \t*]*dismissed:[ \t*]*/)) { r = substr(rest, RLENGTH + 1); sub(/[ \t]+$/, "", r); if (words(r) >= 3) ok = 1 }
        else if (find || sec == "verify") ok = 1 }
      END { exit !ok }' "$TD/r" || printf '%s\n' "$id"
  done)"
  if [ -n "$open_d" ]; then
    echo "MISMATCH: doubts written down in this review but not settled (make each a finding, a \"To verify\" entry, or \"<id> dismissed: <reason>\"):"
    printf '%s\n' "$open_d" | while IFS= read -r id; do grep "^$id	" "$TD/doubts" | tr '\t' ' ' | sed 's/^/  /'; done; exit 1
  fi
fi
# A limit somebody knows about is a finding, a "To verify" entry or a settled doubt, never a remark.
awk '/^[ \t]*```/ { fence = !fence; next } fence { next }
  /^#+ / { sec = (tolower($0) ~ /to verify/) } /^[ \t]*\*\*/ && !/\[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\]/ { sec = (tolower($0) ~ /^[ \t]*\*\*to verify/) }
  /\[(CRITICAL|HIGH|MEDIUM|LOW|NIT)\]/ { find = 1 } /^[ \t]*$/ { find = 0 }
  { l = tolower($0); gsub(/no (other )?known/, "", l) }
  l ~ /known (limit|limitation|issue)s?([^a-z]|$)/ && !find && !sec && $0 !~ /D-[0-9]+/ { print "  " NR ": " substr($0, 1, 160) }' "$TD/r" > "$TD/limits"
if [ -s "$TD/limits" ]; then
  echo "MISMATCH: a known limit is mentioned but is no finding (make it one, with what goes wrong; the developer decides whether to accept it):"; head -n 5 "$TD/limits"; exit 1
fi
# 7. A playbook id the review cites must have been loaded (playbook.sh show, or printed by the prep
# report). Ids after the "|" of the "Playbook: <applied> | <considered>" line were only considered.
if [ -n "$rdir" ]; then
  grep -hoE '^### [A-Z]+-[0-9]+' "$here"/playbooks/*.md 2>/dev/null | sed 's/^### //' | sort -u > "$TD/ids"
  sed -E 's/(Playbook:[^|]*)\|.*/\1/' "$TD/r" | grep -oE '[A-Z]+-[0-9]+' | sort -u | grep -xF -f "$TD/ids" > "$TD/cited" || true
  cat "$(review_root)"/*/playbook 2>/dev/null | sort -u > "$TD/loaded" || true
  miss="$(grep -vxF -f "$TD/loaded" "$TD/cited" | tr '\n' ' ')"
  if [ -n "$miss" ]; then echo "MISMATCH: the review cites playbook entries it never loaded: $miss- read them with scripts/playbook.sh show <ID>, then check the claim."; exit 1; fi
fi
# 8. Built and tested: what the header claims against the commands logged since the stamp.
says() { printf '%s' "$hdr" | grep -Eqi "$1: *(yes|partial)"; }
b=no; t=no; says Built && b=yes; says 'Tests run' && t=yes
if [ -n "${logged:-}" ]; then
  ran="$(awk -F'\t' -v t="${t0:-0}" '$1 >= t && ($3 == "build" || $3 == "test") { print $3 }' "$rl" | sort -u | tr '\n' ' ')"
  case "$t $ran" in "yes "*test*|no*) ;; *) echo "MISMATCH: the header says tests ran, but the log shows no test command during this review."; exit 1 ;; esac
  case "$b $ran" in "yes "*build*|"yes "*test*|no*) ;; *) echo "MISMATCH: the header says it was built, but the log shows no build during this review."; exit 1 ;; esac
fi
[ "$b$t" = yesyes ] || echo "label: read-only review (Built: $b, Tests run: $t)"
# 9. Still the code that was reviewed? Only a pass can be out of date in a way that matters.
if [ "$approves" = 1 ] && [ -n "$stamp" ]; then
  top="$(git rev-parse --show-toplevel 2>/dev/null)"; rk="$(awk -F'\t' '$1 == "head" { print $2; exit }' "$stamp")"
  own="$f"; [ "$f" = - ] || own="$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")"; own="${own#"$(cd "${top:-.}" && pwd -P)"/}"
  w="$(awk -F'\t' '$1 == "watch" { print $2; exit }' "$stamp")"; pn="$(awk -F'\t' '$1 == "pr" { print $2; exit }' "$stamp")"; now=""; what="$w"
  if [ -n "$pn" ]; then
    what="PR $pn"; now="$("$here/scripts/pr-range.sh" "$pn" 2>/dev/null | awk '$1 == "head" { print $2; exit }')"
    [ -n "$now" ] || echo "note: PR $pn could not be read again, so nothing shows whether it moved since the review."
  elif [ -n "$w" ]; then now="$w"; fi
  : > "$TD/moved"
  if [ -n "$now" ]; then git -C "$top" diff --name-only "$rk" "$now" > "$TD/moved" 2>/dev/null || { [ -n "$pn" ] || echo "$what is gone" > "$TD/moved"; }
  else what="the working tree"; awk -F'\t' '$1 == "blob"' "$stamp" | while IFS="$(printf '\t')" read -r _ h p; do
    [ "$(cd "$top" && git hash-object -- "$p" 2>/dev/null || echo gone)" = "$h" ] || printf '%s\n' "$p"; done > "$TD/moved"; fi
  grep -v '^\.forge/' "$TD/moved" | grep -vxF -e "$own" > "$TD/moved2"   # saving the review itself changes nothing
  if [ -s "$TD/moved2" ]; then
    echo "MISMATCH: $what changed after this review ($(grep -c . "$TD/moved2") file(s)), so the pass is of older code. Review the change since ${rk#local-} and write a new verdict:"
    head -n 8 "$TD/moved2" | sed 's/^/  /'; exit 1
  fi
fi
echo "ok: the verdict is not softer than the findings."
exit 0
