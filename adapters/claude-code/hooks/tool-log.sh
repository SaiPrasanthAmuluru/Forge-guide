#!/usr/bin/env bash
# tool-log.sh - Claude Code PostToolUse hook: log which files were really read, so that
# scripts/verdict-check.sh can compare a review's "HIGH read: N/N" with what happened.
# One line per call in <state>/logs/.review/files-read: time, session, kind (read, search, edit,
# run, build, test, or review when review-prep.sh ran), path relative to the checkout ("*" for a diff of the whole range, "-" for none). Counted as
# read: the Read tool, git-safe.sh or git diff/show of a path, and cat, sed, head, tail or nl of a file.
# Only paths are written, never contents or commands. Silent, never blocks: every failure exits 0.
# It also counts the reads and searches a session makes before its first edit. At FORGE_EXPLORE_CAP of
# them (default 40, 0 turns it off) it tells the agent once to write down why it needs more, or to
# start; a warning, never a block. Subagents and a session whose review is in progress are not warned.
# A call that starts with "cd <other checkout> &&", or names a file in one, is logged there when that
# checkout has a review in progress: a reviewer often works from outside the project it reviews.
# FORGE_TOOL_LOG=off turns it off. Needs python3.
set -u
[ "${FORGE_TOOL_LOG:-on}" = off ] && exit 0
fh="${FORGE_HOME:-$(cd "$(dirname "$0")/../../.." && pwd)}"
[ -f "$fh/scripts/_review_state.sh" ] && command -v python3 >/dev/null 2>&1 || exit 0
input="$(cat)"
# line 1: the session's folder; line 2: the folder the call works in, when it names one
dirs="$(printf '%s' "$input" | python3 -I -c 'import json, os, re, shlex, sys
try:
    d = json.load(sys.stdin); i = d.get("tool_input") or {}; cwd = str(d.get("cwd", "")); print(cwd)
    p = i.get("file_path") or i.get("notebook_path") or ""; to = os.path.dirname(os.path.join(cwd, str(p))) if p else ""
    if d.get("tool_name") == "Bash":
        w = shlex.split(re.split(r"&&|\|\||[;|\n]", str(i.get("command", "")))[0])
        to = os.path.join(cwd, os.path.expanduser(w[1])) if len(w) == 2 and w[0] == "cd" else ""
    print(to)
except Exception: pass' 2>/dev/null)"
cwd="$(printf '%s\n' "$dirs" | sed -n 1p)"; to="$(printf '%s\n' "$dirs" | sed -n 2p)"
[ -d "$cwd" ] && cd "$cwd" 2>/dev/null || exit 0
top="$(git rev-parse --show-toplevel 2>/dev/null)"
if [ -d "$to" ] && t="$(git -C "$to" rev-parse --show-toplevel 2>/dev/null)" && [ "$t" != "$top" ] && (
  # shellcheck source=scripts/_state.sh
  cd "$t" && . "$fh/scripts/_state.sh" && . "$fh/scripts/_review_state.sh" && rd="$(review_current)" &&
    [ -n "$(find "$rd" -name 'stamp-*' -mmin -120 2>/dev/null | head -n 1)" ] ) 2>/dev/null; then cd "$to" && top="$t"; fi
[ -n "$top" ] || exit 0
# shellcheck source=scripts/_state.sh
. "$fh/scripts/_state.sh"
# shellcheck source=scripts/_review_state.sh
. "$fh/scripts/_review_state.sh"
if [ -z "${FORGE_REVIEW_DIR:-}" ]; then state_dirs 2>/dev/null || exit 0; fi
root="$(review_root)"; mkdir -p "$root" 2>/dev/null || exit 0
# a review reads on purpose: its stamp was written in the last two hours
reviewing=0; rd="$(review_current)" && [ -n "$(find "$rd" -name 'stamp-*' -mmin -120 2>/dev/null | head -n 1)" ] && reviewing=1
printf '%s' "$input" | python3 -I -c '
import json, os, re, shlex, sys, time
log, top, cwd, cap, reviewing = sys.argv[1:6]
try: d = json.load(sys.stdin)
except Exception: sys.exit(0)
tool = d.get("tool_name", ""); i = d.get("tool_input") or {}; out = []
def rel(p):
    p = os.path.realpath(os.path.join(cwd, p)); t = os.path.realpath(top)
    if p == t: return "*"
    return p[len(t) + 1:] + ("/" if os.path.isdir(p) else "") if p.startswith(t + "/") else None
if tool == "Read": out = [("read", rel(str(i.get("file_path", ""))) or "-")]
elif tool in ("Grep", "Glob"): out = [("search", "-")]
elif tool in ("Edit", "Write", "NotebookEdit", "MultiEdit"): out = [("edit", rel(str(i.get("file_path") or i.get("notebook_path") or "")) or "-")]
elif tool == "Bash":
    for part in re.split(r"&&|\|\||[;|\n]", str(i.get("command", ""))):
        try: w = shlex.split(part)
        except ValueError: w = part.split()
        if not w: continue
        while w and re.match(r"[A-Za-z_]\w*=", w[0]): w = w[1:]
        if not w: continue
        cmd = os.path.basename(w[0]); a = w[1:]; line = " ".join([cmd] + a)
        if cmd == "review-prep.sh": out.append(("review", "-")); continue
        if re.match(r"(xcodebuild|xcrun|swift|go|cargo|dotnet|make|npm|pnpm|yarn|bun|npx|gradle|gradlew|mvn|mvnw|bazel|flutter|bundle|fastlane|rake|python3?)\b.*\b(test|tests|test-without-building|unittest|pytest|jest|vitest|check)\b|(pytest|jest|vitest|rspec|phpunit|ctest|tox)\b", line):
            out.append(("test", "-")); continue
        if cmd == "xcodebuild" and not re.search(r" -(list|version|showsdks|showBuildSettings|showdestinations)", line) or re.match(r"(swift|go|cargo|dotnet|npm run|pnpm|yarn|bun run|bazel|flutter) (build|compile)\b|(gradle|gradlew|mvn|mvnw)\b.*\b(assemble|build|compile|package)|(make|tsc|swiftc|javac)( |$)", line):
            out.append(("build", "-")); continue
        if cmd in ("git-safe.sh", "git") and a and a[0] in ("diff", "show"):
            flags = [x for x in a if x.startswith("-") and x != "--"]
            if any(re.match(r"--(stat|shortstat|numstat|name-only|name-status|summary|dirstat|quiet)", x) for x in flags) or "-s" in flags: continue
            paths = []
            for x in a[1:]:
                if x.startswith("-") or ".." in x: continue
                p = x.split(":", 1)[1] if ":" in x else x
                r = rel(os.path.join(top, p)) if ":" in x else rel(p)
                if ":" in x and r and (r == "*" or r.endswith("/")): continue   # show REV:folder only lists names
                if ":" in x or os.path.exists(os.path.join(cwd, p)) or "--" in a and a.index(x) > a.index("--"): paths.append(r or "-")
            out += [("read", p) for p in paths] or [("read", "*")]
        elif cmd in ("cat", "sed", "head", "tail", "nl"):
            out += [("read", rel(x) or "-") for x in a if not x.startswith("-") and os.path.isfile(os.path.join(cwd, x))]
        elif cmd in ("grep", "rg", "find") or cmd == "git-safe.sh" and a[:1] == ["grep"] or cmd == "git" and a[:1] == ["grep"]: out.append(("search", "-"))
    if not out: out = [("run", "-")]
if not out: sys.exit(0)
sid = re.sub(r"[^A-Za-z0-9-]", "", str(d.get("session_id", "")))[:36] or "-"
agent = re.sub(r"[^A-Za-z0-9-]", "", str(d.get("agent_id") or ""))[:36]
if agent: sid += "." + agent
now = int(time.time())
lock = open(log + ".lock", "w")   # hooks can run at the same time
try:
    import fcntl; fcntl.flock(lock, fcntl.LOCK_EX)
except Exception: pass
with open(log, "a") as f:
    for k, p in out: f.write("%d\t%s\t%s\t%s\n" % (now, sid, k, re.sub(r"[\t\n]", " ", p)))
cap = int(cap) if cap.isdigit() else 40
if cap and not agent and reviewing != "1" and out[0][0] in ("read", "search"):
    mine = [l.split("\t")[2] for l in open(log) if l.split("\t")[1:2] == [sid]]
    looked = sum(k in ("read", "search") for k in mine)
    if "edit" not in mine and looked >= cap > looked - len(out):
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext":
            "Forge-guide: %d reads and searches so far and no edit yet. If this task ends in a code change, say in one line what is still unknown and why it needs more reading (it goes in the phase log), then read only that; otherwise start the change. If the task is a question or a review, carry on." % looked}}))
if os.path.getsize(log) > 600000:   # keep the last day, and at least the newest part
    old = open(log).readlines(); day = sum(int(l.split("\t")[0]) > now - 86400 for l in old if l[:1].isdigit())
    if day * 4 > len(old) * 3 and os.path.getsize(log) < 20000000: sys.exit(0)   # nearly all recent: nothing worth cutting
    keep = old[-max(3000, day):]; open(log + ".tmp", "w").writelines(keep); os.replace(log + ".tmp", log)
' "$root/files-read" "$top" "$PWD" "${FORGE_EXPLORE_CAP:-40}" "$reviewing" 2>/dev/null
exit 0
