#!/usr/bin/env bash
# session-end.sh - Claude Code SessionEnd hook: log what the session used, then refresh the report.
# Reads the session transcript (and its subagents' transcripts) and writes one row per session to
# <state>/logs/session-ledger.md through scripts/session-ledger.sh (a resumed session replaces its
# row), then rewrites <state>/logs/metrics.md with scripts/report-metrics.sh. No command to run.
#
# Hook use: reads {"session_id","transcript_path","cwd","hook_event_name"} on stdin. As SessionEnd
# it logs that session. As SessionStart (startup) it catches up in the background, so the start
# never waits: the 20 most recent earlier transcripts of the same project whose size or time
# changed since they were last handled (<state>/logs/.session-seen) are logged, because a session
# left open in a desktop app may never send SessionEnd. The report is rewritten once per run.
# By hand:  session-end.sh <transcript.jsonl>...   (backfill earlier sessions; same rules)
# Logs only sessions run inside a git checkout and with at least one tool call. Never blocks the
# session: every failure exits 0. FORGE_SESSION_LOG=off turns it off. Needs python3.
set -u
[ "${FORGE_SESSION_LOG:-on}" = off ] && exit 0
fh="${FORGE_HOME:-$(cd "$(dirname "$0")/../../.." && pwd)}"
[ -x "$fh/scripts/session-ledger.sh" ] || exit 0
command -v python3 >/dev/null 2>&1 || exit 0
if [ "${1:-}" = --stdin ]; then list="$(cat)"; cwd_in="${FORGE_CATCHUP_CWD:-}"   # background catch-up
elif [ "$#" -gt 0 ]; then list="$(printf '%s\n' "$@")"; cwd_in=""
else
  input="$(cat)"
  list="$(printf '%s' "$input" | python3 -I -c 'import json,sys
try: print(json.load(sys.stdin).get("transcript_path",""))
except Exception: pass' 2>/dev/null)"
  cwd_in="$(printf '%s' "$input" | python3 -I -c 'import json,sys
try: print(json.load(sys.stdin).get("cwd",""))
except Exception: pass' 2>/dev/null)"
  event="$(printf '%s' "$input" | python3 -I -c 'import json,sys
try: print(json.load(sys.stdin).get("hook_event_name",""))
except Exception: pass' 2>/dev/null)"
  if [ "$event" = SessionStart ]; then
    # only a git checkout has a state folder; never create .forge anywhere else
    [ -n "$list" ] && [ -d "$cwd_in" ] && git -C "$cwd_in" rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
    seen="$(cd "$cwd_in" && "$fh/scripts/session-ledger.sh" seen-path 2>/dev/null)"
    list="$(python3 -I - "$list" "$seen" <<'CATCHUP' 2>/dev/null
import glob, os, sys
cur, seen = sys.argv[1], sys.argv[2]
done = {}
try:
    for line in open(seen):
        p = line.split()
        if len(p) == 2: done[p[0]] = p[1]
except OSError:
    pass
def key(t):
    st = os.stat(t); return "%d-%d" % (st.st_mtime, st.st_size)
c = [t for t in glob.glob(os.path.join(os.path.dirname(cur), "*.jsonl")) if t != cur]
c = [t for t in c if done.get(os.path.basename(t)) != key(t)]
for t in sorted(c, key=os.path.getmtime, reverse=True)[:20]: print(t)
CATCHUP
)"
    [ -n "$list" ] || exit 0
    ( printf '%s\n' "$list" | FORGE_CATCHUP_CWD="$cwd_in" "$0" --stdin >/dev/null 2>&1 & ) ; exit 0
  fi
fi
printf '%s\n' "$list" | { logged=""; while IFS= read -r t; do
  [ -f "$t" ] || continue
  mark="$(python3 -I -c 'import os,sys; st=os.stat(sys.argv[1]); print("%d-%d" % (st.st_mtime, st.st_size))' "$t" 2>/dev/null)"
  row="$(FORGE_HOME="$fh" python3 -I - "$t" <<'PY' 2>/dev/null
import glob, json, os, sys, datetime
t = sys.argv[1]; fh = os.environ.get("FORGE_HOME", "")
def entries(path):
    for line in open(path, encoding="utf-8", errors="replace"):
        try:
            yield json.loads(line)
        except ValueError:
            continue
def ts(s):
    try:
        x = datetime.datetime.fromisoformat(s.replace("Z", "+00:00"))
        return x if x.tzinfo else x.replace(tzinfo=datetime.timezone.utc)
    except Exception:
        return None
def scan(path):
    """usage summed once per message id, tool calls, prompts, timestamps, toolkit files read"""
    seen = {}; tools = 0; prompts = 0; times = []; model = ""; cwd = ""; sid = ""; reads = set(); scripts = set()
    first = 0; peak = 0; rounds = []; last = {}   # context size at the first edit and at its largest; tokens per prompt
    for o in entries(path):
        if o.get("timestamp"):
            x = ts(o["timestamp"]);  times.append(x) if x else None
        cwd = cwd or o.get("cwd", ""); sid = sid or o.get("sessionId", "")
        m = o.get("message") if isinstance(o.get("message"), dict) else {}
        if o.get("type") == "assistant":
            mid = m.get("id") or o.get("uuid")
            if m.get("usage"):
                seen[mid] = (m["usage"], m.get("model") or model)
                g = m["usage"]; fresh = (g.get("input_tokens") or 0) + (g.get("cache_creation_input_tokens") or 0)
                ctx = fresh + (g.get("cache_read_input_tokens") or 0); peak = max(peak, ctx)
                if rounds: last[mid] = (len(rounds) - 1, fresh + (g.get("output_tokens") or 0))
            model = m.get("model") or model
            for c in m.get("content") or []:
                if isinstance(c, dict) and c.get("type") == "tool_use":
                    tools += 1
                    inp = c.get("input") or {}
                    if not first and c.get("name") in ("Edit", "Write", "MultiEdit", "NotebookEdit"): first = peak and ctx
                    p = str(inp.get("file_path") or "")
                    if fh and p.startswith(fh + "/"):
                        reads.add(p[len(fh) + 1:])
                    cmd = str(inp.get("command") or "")
                    if fh and (fh + "/scripts/") in cmd:
                        for w in cmd.split():
                            if w.startswith(fh + "/scripts/"):
                                scripts.add(os.path.basename(w))
        elif o.get("type") == "user" and not o.get("isSidechain") and isinstance(m.get("content"), str):
            prompts += 1; rounds.append(0)
    u = {"in": 0, "cw": 0, "cr": 0, "out": 0}
    for usage, _ in seen.values():
        u["in"] += usage.get("input_tokens") or 0
        u["cw"] += usage.get("cache_creation_input_tokens") or 0
        u["cr"] += usage.get("cache_read_input_tokens") or 0
        u["out"] += usage.get("output_tokens") or 0
    for i, n in last.values(): rounds[i] += n
    times = sorted(x for x in times if x)
    wall = (times[-1] - times[0]).total_seconds() / 60 if len(times) > 1 else 0
    # active time: gaps over 5 minutes are the developer away, not work
    active = sum(min((b - a).total_seconds(), 300) for a, b in zip(times, times[1:])) / 60
    return dict(u=u, tools=tools, prompts=prompts, wall=wall, active=active, model=model, cwd=cwd,
                sid=sid, start=times[0] if times else None, reads=reads, scripts=scripts,
                first=first, peak=peak, rounds=[x for x in rounds if x])
# The id in the ledger is the name of the transcript: a forked session starts with entries copied
# from its parent, which still carry the id of the parent and would replace its row.
s = scan(t)
if not s["sid"] or s["tools"] == 0 or not s["cwd"]:
    sys.exit(0)
# subagents: <session dir>/subagents/agent-*.jsonl with agent-*.meta.json naming the agent type
sub_n = 0; sub_tok = 0; rev = []
for f in sorted(glob.glob(os.path.join(os.path.splitext(t)[0], "subagents", "agent-*.jsonl"))):
    a = scan(f); sub_n += 1
    tok = sum(a["u"].values()); sub_tok += tok
    s["reads"] |= a["reads"]; s["scripts"] |= a["scripts"]
    try:
        kind = json.load(open(f[:-len(".jsonl")] + ".meta.json")).get("agentType", "")
    except Exception:
        kind = ""
    if kind == "forge-reviewer" or "review-prompt.md" in " ".join(a["reads"]):
        rev.append((a["active"], tok, a["tools"]))
def files_read(names, cap=400):
    out = []
    for x in names:
        if len(" ".join(out + [x])) > cap: break
        out.append(x)
    return " ".join(out) or "-"
r = s["reads"]
path = ("review" if rev or "review/review-prompt.md" in r else
        "full" if "memory/workflow.md" in r or "memory/workflow-spec.md" in r else
        "lite" if "final-check.sh" in s["scripts"] else "none")
u = s["u"]; total = sum(u.values()) + sub_tok
revs = "%d / %.1f min / %dk tok / %d calls" % (len(rev), sum(x[0] for x in rev) / len(rev), sum(x[1] for x in rev) / len(rev) / 1000, sum(x[2] for x in rev) / len(rev)) if rev else "0"
print("\t".join(str(x) for x in [
    s["start"].astimezone().strftime("%Y-%m-%d %H:%M") if s["start"] else "-",
    os.path.splitext(os.path.basename(t))[0][:8], os.path.basename(s["cwd"]), s["model"] or "-",
    "%.0f" % s["wall"], "%.0f" % s["active"], s["prompts"], s["tools"],
    u["in"] + u["cw"], u["cr"], u["out"], sub_n, sub_tok, total, path, revs,
    files_read(sorted(x for x in r if not x.startswith("logs/"))),
    "%d / %d" % (s["first"], s["peak"]),
    "%d / %d" % (sum(s["rounds"]) / len(s["rounds"]), max(s["rounds"])) if s["rounds"] else "-", s["cwd"]]))
PY
)" || continue
  cwd="$(printf '%s' "$row" | awk -F'\t' '{ print $NF }')"
  # nothing to log (no tool calls) or a folder outside git: mark it handled in the catch-up
  # project's state, so it is not parsed again on every start
  if [ -z "$cwd" ] || ! { [ -d "$cwd" ] && git -C "$cwd" rev-parse --is-inside-work-tree >/dev/null 2>&1; }; then
    [ -n "${cwd_in:-}" ] && [ -d "$cwd_in" ] && ( cd "$cwd_in" && "$fh/scripts/session-ledger.sh" seen "$(basename "$t")" "$mark" ) >/dev/null 2>&1
    continue
  fi
  # a session with nothing to log (no tool calls) is still marked handled, so catch-up skips it
  if ( cd "$cwd" && printf '%s\n' "$row" | "$fh/scripts/session-ledger.sh" add --no-refresh ) >/dev/null 2>&1; then
    ( cd "$cwd" && "$fh/scripts/session-ledger.sh" seen "$(basename "$t")" "$mark" ) >/dev/null 2>&1
    printf '%s\n' "$logged" | grep -qxF -e "$cwd" || logged="$logged$cwd
"   # one folder per line: a path may contain spaces
  fi
done
printf '%s' "$logged" | while IFS= read -r d; do ( cd "$d" && "$fh/scripts/session-ledger.sh" refresh ) >/dev/null 2>&1; done; }
exit 0
