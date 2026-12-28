#!/usr/bin/env bash
# report-metrics.sh - turn the three ledgers into the numbers the session report needs.
# Usage: report-metrics.sh [--share] [--check] [--since] [YYYY-MM-DD[ HH:MM]]   (also YYYY-MM-DDTHH:MM)
# --share: safe to send to others. Counts, severities, modes and tokens only: no project or task
#   names, notes, causes, playbook ids or file names; a type, mode or severity outside the known
#   words is counted as "other".
# Ledger rows carry "YYYY-MM-DD HH:MM" (older rows only the date, read as 00:00), so --since can
# start at a time of day, e.g. the start of this session.
# Reads <state>/logs/{token-ledger,phase-ledger,findings-ledger}.md. Read-only; prints Markdown.
# --check: exit 3 when the task rows and the phase rows differ by more than 5%. Log what is missing as a
#   row of its own (type "other": failed attempts, guide edits), so the gap has a name.
# Rows with unknown tokens are counted but excluded from sums; nothing is invented.
set -eu
# shellcheck source=scripts/_state.sh disable=SC2154
. "$(dirname "$0")/_state.sh"
check=0; for a in "$@"; do shift; if [ "$a" = --check ]; then check=1; else set -- "$@" "$a"; fi; done
share=0; [ "${1:-}" = "--share" ] && { share=1; shift; }
[ "${1:-}" = "--since" ] && shift
[ "${2:-}" = "--share" ] && share=1
since="${1:-0000-00-00}"
case "$since" in
  [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) since="$since 00:00" ;;
  [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][T\ ][0-9][0-9]:[0-9][0-9]) since="$(printf '%s' "$since" | tr 'T' ' ')" ;;
  *) echo "since: use YYYY-MM-DD or YYYY-MM-DD HH:MM" >&2; exit 2 ;;
esac
t="$state/logs/token-ledger.md"; p="$state/logs/phase-ledger.md"; fl="$state/logs/findings-ledger.md"
for x in "$t" "$p" "$fl"; do [ -f "$x" ] || echo "(missing: $x - that section will be empty)" >&2; done
[ -f "$t" ] || t=/dev/null; [ -f "$p" ] || p=/dev/null; [ -f "$fl" ] || fl=/dev/null

full_report() {
awk -F'|' -v since="$since" -v T="$t" -v P="$p" -v F="$fl" '
function trim(s){gsub(/^[ \t]+|[ \t]+$/,"",s);return s}
function num(s,  m){s=tolower(trim(s));gsub(/[~,]/,"",s);m=1
  if(s ~ /k$/){m=1000;sub(/k$/,"",s)} else if(s ~ /m$/){m=1000000;sub(/m$/,"",s)}
  if(s !~ /^[0-9]+(\.[0-9]+)?$/) return -1
  return s*m}
function isrow(d){return d ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]( [0-9][0-9]:[0-9][0-9])?$/}
function at(d){return (length(d)==10)? d " 00:00" : d}
function pct(a,b){return (b>0)? sprintf("%.0f%%",100*a/b) : "n/a"}
function ext(s){return (s=="human-reviewer"||s=="other-agent"||s=="ci"||s=="production")}
FILENAME==T { d=trim($2); if(!isrow(d)||at(d)<since) next
  nt++; ty=trim($4); tk=num($6); task=trim($3); key[task]=1
  tcount[ty]++; if(tk>=0){tsum[ty]+=tk; tall+=tk; tokd[task]+=tk; tk_n++} else unk++
  cl+=trim($7); rg+=trim($8)
  nt_=tolower($10); if(nt_ ~ /outcome: *accepted/) oa++; else if(nt_ ~ /outcome: *edited/) oe++; else if(nt_ ~ /outcome: *rejected/) orj++
  ids[task]=ids[task] " " trim($9)
  n=split(trim($9),a,/[ ,]+/); for(i=1;i<=n;i++) if(a[i] ~ /^[A-Za-z]+-[0-9]+$/){loaded[a[i]]++; loadedTasks++}
  next }
FILENAME==P { d=trim($2); if(!isrow(d)||at(d)<since) next
  ph=trim($4); tk=num($5); fr=num($6); why=trim($7); task=trim($3)
  np++; if(tk>=0){psum[ph]+=tk; pall+=tk; ptask[task]+=tk; if(ph=="rework") rw+=tk}
  if(fr>=0){frsum+=fr; frtask[task]+=fr}
  if(why!="" && why!="-"){cause[why]++; causeTok[why]+=(tk>0?tk:0)}
  next }
FILENAME==F { d=trim($2); if(!isrow(d)||at(d)<since) next
  nf++; task=trim($3); sev=trim($4); fb=trim($5); st=trim($6); sh=trim($7); id=trim($8)
  by[fb]++; if(st=="true"){tr++; byTrue[fb]++; sevc[sev]++; if(ext(fb)){esc++; if(sh!="" && sh!="-") miss[sh]++}}
  else if(st=="false-positive"){fp++; byFP[fb]++} else wv++
  if(id!="" && id!="-" && st=="true"){hit[id]++; if((" " ids[task] " ") !~ ("[ ,]" id "[ ,]")) notloaded[id]++; hitN++}
  next }
END{
 print "# Metrics" (since!="0000-00-00 00:00" ? " since " since : "")
 print ""
 print "## Tokens by task type"
 if(nt==0) print "No token-ledger rows. Log each task with scripts/ledger-append.sh."
 else { print "| Type | Tasks | Tokens (sum) | Per task |"; print "|---|---|---|---|"
  for(k in tcount) printf "| %s | %d | %d | %d |\n", k, tcount[k], tsum[k], (tcount[k]>0? tsum[k]/tcount[k]:0)
  printf "\n%d task rows, %d with no token figure (excluded from sums). Clarification rounds: %d. Full-file regenerations: %d.\n", nt, unk, cl, rg
  if(tk_n>0) printf "Reconciliation: %d task rows with a figure sum to %d; average %d per row (that sum / those rows).\n", tk_n, tall, tall/tk_n
  if(tk_n>0 && pall>0){ gap=tall-pall; if(gap<0) gap=-gap; big=(tall>pall?tall:pall); printf "Phase rows sum to %d; difference %d (%.1f%%)%s\n", pall, gap, 100*gap/big, (100*gap/big>5 ? ": MISMATCH, some work is in one ledger and not in the other." : ".") }
  printf "Sample: %d measured tasks.%s\n", tk_n, (tk_n<10 ? " Under 10, so treat any trend as noise." : "")
  if(oa+oe+orj>0 && oa+oe+orj<10) printf "\n**Developer outcome** (rows noted `outcome: accepted|edited|rejected`): accepted %d, edited %d, rejected %d. Too few rows (%d, needs 10) for a rate.\n", oa, oe, orj, oa+oe+orj
  else if(oa+oe+orj>0) printf "\n**Developer outcome** (rows noted `outcome: accepted|edited|rejected`): accepted %d, edited %d, rejected %d = %s accepted as is. Rejections and heavy edits are the adoption signal: read their notes first.\n", oa, oe, orj, pct(oa, oa+oe+orj)
  else print "\nNo `outcome: accepted|edited|rejected` notes in the ledger yet; add one to the Notes of each task once the developer has looked at the result." }
 print ""
 print "## Costliest tasks"
 c="sort -t\"|\" -k1,1nr | head -5"
 for(k in tokd) print tokd[k] "|" k | c
 close(c)
 print ""
 print "## Where the tokens went (by phase)"
 if(np==0) print "No phase-ledger rows. Log phases with scripts/phase-log.sh (map, flow, questions, scans, generate, self-check, review, rework)."
 else { print "| Phase | Tokens | Share |"; print "|---|---|---|"
  split("map flow questions scans generate self-check review rework report other",o," ")
  for(i=1;i<=10;i++) if(o[i] in psum) printf "| %s | %d | %s |\n", o[i], psum[o[i]], pct(psum[o[i]],pall)
  ctx=psum["map"]+psum["flow"]+psum["questions"]+psum["scans"]
  printf "\nContext-building (map+flow+questions+scans) is %s of phase tokens; rework is %s. Files read in total: %d.\n", pct(ctx,pall), pct(rw,pall), frsum
  print ""; print "### Why more context was needed (cause tags you logged)"
  for(k in cause) printf "%d|%s|%d\n", causeTok[k], k, cause[k] | "sort -t\"|\" -k1,1nr | head -8"
  close("sort -t\"|\" -k1,1nr | head -8") }
 print ""
 print "## Findings and misses"
 if(nf==0) print "No findings-ledger rows. Log each finding with scripts/finding-log.sh."
 else {
  printf "Findings logged: %d (true %d, false-positive %d, waived %d).\n", nf, tr, fp, wv
  printf "**Escapes** (found after our own passes by a human reviewer, another agent, CI or production): %d of %d true findings = %s.\n", esc, tr, pct(esc,tr)
  print ""; print "| Found by | True | False positive | Precision |"; print "|---|---|---|---|"
  for(k in by) printf "| %s | %d | %d | %s |\n", k, byTrue[k], byFP[k], pct(byTrue[k], byTrue[k]+byFP[k])
  print ""; print "### What should have caught the escapes (fix these checks first)"
  e=0; for(k in miss){ printf "%d|%s\n", miss[k], k | "sort -t\"|\" -k1,1nr | head -8"; e=1 }
  close("sort -t\"|\" -k1,1nr | head -8")
  if(!e) print "none logged (or no escapes)."
  rt=psum["review"]; rf=byTrue["independent-pass"]+byTrue["own-review"]; if(rt>0 && rf>0) printf "\nReview-phase tokens per true finding the review itself found: about %d.\n", rt/rf }
 print ""
 print "## Playbook entries"
 if(hitN==0 && loadedTasks==0) print "No playbook IDs logged yet."
 else {
  for(k in hit) if(!(k in loaded)) { print "- Cited by a finding but never recorded as loaded: " k " (" hit[k] "x) - the rule existed and was not loaded: fix retrieval." ; nl++ }
  for(k in notloaded) if(k in loaded) print "- " k ": a finding cited it in " notloaded[k] " task(s) where it was NOT loaded - retrieval miss."
  for(k in loaded) if(!(k in hit)) { lo = lo " " k "(" loaded[k] ")" }
  print "- Loaded but never hit by a finding (prune or keep, decide on more data):" (lo==""?" none":lo)
 }
}' "$t" "$p" "$fl"
}
if [ "$check" = 1 ]; then
  out="$(full_report)"; printf '%s\n' "$out" | grep -E '^(Reconciliation|Phase rows)' || echo "nothing to compare: no measured rows in both ledgers"
  case "$out" in *": MISMATCH,"*) exit 3 ;; esac; exit 0
fi
if [ "$share" = 1 ]; then
  awk -F'|' -v since="$since" -v T="$t" -v P="$p" -v F="$fl" '
function trim(s){gsub(/^[ \t]+|[ \t]+$/,"",s);return s}
function num(s,  m){s=tolower(trim(s));gsub(/[~,]/,"",s);m=1
  if(s ~ /k$/){m=1000;sub(/k$/,"",s)} else if(s ~ /m$/){m=1000000;sub(/m$/,"",s)}
  return (s ~ /^[0-9]+(\.[0-9]+)?$/)? s*m : -1}
function known(s, list){s=trim(s); return index(" " list " ", " " s " ") && s!="" ? s : "other"}
function row(d){d=trim(d); if(d !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) return 0; return ((length(d)==10)? d " 00:00" : d) >= since}
!row($2) { next }
FILENAME==T { k=known($4,"gen fix review merge report"); tc[k]++; m=known($5,"strict standard fast"); mc[m]++; x=num($6); if(x>=0){tt[k]+=x; tm[k]++; mt[m]+=x; mm[m]++}; next }
FILENAME==P { k=known($4,"map flow questions scans generate self-check review rework report other"); x=num($5); if(x>=0){pt[k]+=x; pall+=x}; next }
FILENAME==F { s=known($4,"CRITICAL HIGH MEDIUM LOW NIT"); st=known($6,"true false-positive waived"); f[s SUBSEP st]++; fs[s]=1; by[known($5,"self-check scan own-review independent-pass human-reviewer other-agent ci production")]++ }
END {
  print "# Metrics (shareable)" (since!="0000-00-00 00:00" ? " since " since : ""); print ""
  print "| Task type | Tasks | With a token figure | Tokens |"; print "|---|---|---|---|"
  n=split("gen fix review merge report other",o," "); for(i=1;i<=n;i++) if(o[i] in tc) printf "| %s | %d | %d | %d |\n", o[i], tc[o[i]], tm[o[i]], tt[o[i]]
  print ""; print "| Mode | Tasks | With a token figure | Tokens |"; print "|---|---|---|---|"
  n=split("strict standard fast other",o," "); for(i=1;i<=n;i++) if(o[i] in mc) printf "| %s | %d | %d | %d |\n", o[i], mc[o[i]], mm[o[i]], mt[o[i]]
  print ""; print "| Phase | Tokens |"; print "|---|---|"
  n=split("map flow questions scans generate self-check review rework report other",o," "); for(i=1;i<=n;i++) if(o[i] in pt) printf "| %s | %d |\n", o[i], pt[o[i]]
  print ""; print "| Severity | True | False positive | Waived |"; print "|---|---|---|---|"
  n=split("CRITICAL HIGH MEDIUM LOW NIT other",o," "); for(i=1;i<=n;i++) if(o[i] in fs) printf "| %s | %d | %d | %d |\n", o[i], f[o[i] SUBSEP "true"], f[o[i] SUBSEP "false-positive"], f[o[i] SUBSEP "waived"]
  print ""; print "| Found by | Findings |"; print "|---|---|"
  n=split("self-check scan own-review independent-pass human-reviewer other-agent ci production other",o," "); for(i=1;i<=n;i++) if(o[i] in by) printf "| %s | %d |\n", o[i], by[o[i]]
}' "$t" "$p" "$fl"
else full_report; fi

# Sessions: written automatically by the session-end hook (scripts/session-ledger.sh).
sl="$state/logs/session-ledger.md"
echo
echo "## Sessions (automatic)"
if [ ! -f "$sl" ]; then echo "No session-ledger rows yet: the session-end hook writes one per session (adapters/)."; exit 0; fi
awk -F'|' -v since="$since" -v share="$share" '
function trim(s){gsub(/^[ \t]+|[ \t]+$/,"",s);return s}
function med(a, n,   i, j, t){ for(i=2;i<=n;i++){t=a[i];for(j=i-1;j>=1&&a[j]>t;j--)a[j+1]=a[j];a[j+1]=t} return n? (n%2? a[(n+1)/2] : (a[n/2]+a[n/2+1])/2) : 0 }
function k(x){ return x>=1000000? sprintf("%.1fM", x/1000000) : x>=1000? sprintf("%.0fk", x/1000) : sprintf("%d", x) }
{ d=trim($2); if(d !~ /^[0-9][0-9][0-9][0-9]-/ || d<since) next
  n++; day[n]=substr(d,1,10); tot[n]=trim($15)+0; act[n]=trim($7)+0; tc[n]=trim($9)+0; inp+=trim($10); cr+=trim($11); out+=trim($12); fr_[n]=trim($10)+trim($12)
  pth=trim($16); pc[pth]++; pt[pth]+=tot[n]; proj[trim($4)]++; sid[n]=trim($3) " " trim($4) " " d
  split(trim($17), r, / *\/ */); if(r[1]+0>0){ rv+=r[1]; rs++; sub(/k tok/,"",r[3]); for(j=1;j<=r[1];j++){ rn++; rmin[rn]=r[2]+0; rtok[rn]=r[3]*1000; rcalls[rn]=r[4]+0 } }
  if(split(trim($19), cx, / *\/ */)==2){ if(cx[1]+0>0) cf[++cfn]=cx[1]+0; if(cx[2]+0>0) cp[++cpn]=cx[2]+0 }
  if(split(trim($20), cx, / *\/ */)==2) rp[++rpn]=cx[1]+0
  m=split(trim($18), fs, " "); for(i=1;i<=m;i++) if(fs[i]!="-") fr[fs[i]]++
  if(day[n]>last) last=day[n] }
END {
  if(n==0){ print "No sessions in this period."; exit }
  for(i=1;i<=n;i++){ T[i]=fr_[i]; A[i]=act[i]; C[i]=tc[i]; all+=tot[i] }
  print "Session rows are lifetime totals: a resumed session keeps one row, and all its tokens count on its first day."
  printf "%d sessions. Per session (main context): median %s fresh tokens (input, cache writes, output), %.0f active min, %d tool calls.\n", n, k(med(T,n)), med(A,n), med(C,n)
  printf "All tokens incl. cache reads and subagents: %s. Fresh: %s input + %s output.\n", k(all), k(inp), k(out)
  if(inp+cr>0) printf "Cache reads are %.0f%% of input (billed far below fresh input): the higher, the cheaper each turn.\n", 100*cr/(inp+cr)
  if(cpn) printf "Context size: median %s at the first edit (%d sessions that edited), %s at its largest. Fresh tokens per prompt: median %s.\n", k(med(cf,cfn)), cfn, k(med(cp,cpn)), k(med(rp,rpn))
  print ""; print "| Path | Sessions | Avg tokens (all) |"; print "|---|---|---|"
  for(p in pc) printf "| %s | %d | %s |\n", p, pc[p], k(pt[p]/pc[p])
  if(rn>0){ for(i=1;i<=rn;i++){ revm[i]=rmin[i]; revt[i]=rtok[i]; revc[i]=rcalls[i] }
    printf "\nReviews: %d in %d sessions; per review (each counted at its session average) median %.1f active min, %s tokens, %d tool calls.\n", rv, rs, med(revm,rn), k(med(revt,rn)), med(revc,rn) }
  # trend: the 7 days up to the newest row against the 7 before
  cmd="date -j -f %Y-%m-%d " last " +%s 2>/dev/null || date -d " last " +%s"; cmd | getline lastsec; close(cmd)
  for(i=1;i<=n;i++){ c="date -j -f %Y-%m-%d " day[i] " +%s 2>/dev/null || date -d " day[i] " +%s"; c | getline s; close(c); age=(lastsec-s)/86400
    if(age<7){ a1++; t1+=tot[i] } else if(age<14){ a2++; t2+=tot[i] } }
  if(a1 && a2) printf "\nTrend: last 7 days %d sessions at %s tokens each; the 7 before %d at %s (%+.0f%%).\n", a1, k(t1/a1), a2, k(t2/a2), 100*((t1/a1)/(t2/a2)-1)
  if(share) exit
  print "\nToolkit files read most (prune what is read often but never helps; see the findings ledger):"
  for(f in fr) printf "%d %s\n", fr[f], f | "sort -rn | head -n 10 | sed \"s/^/- /\""
  close("sort -rn | head -n 10 | sed \"s/^/- /\"")
}' "$sl"
