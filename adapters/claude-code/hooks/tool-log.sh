#!/usr/bin/env bash
# tool-log.sh - Claude Code PostToolUse hook: log which files were really read, so that
# scripts/verdict-check.sh can compare a review's "HIGH read: N/N" with what happened.
# One line per call in <state>/logs/.review/files-read: time, session, kind (read, search, edit or
# run), path relative to the checkout ("*" for a diff of the whole range, "-" for none). Counted as
# read: the Read tool, git-safe.sh or git diff/show of a path, and cat, sed, head, tail or nl of a file.
# Only paths are written, never contents or commands. Silent, never blocks: every failure exits 0.
# FORGE_TOOL_LOG=off turns it off. Needs python3.
set -u
[ "${FORGE_TOOL_LOG:-on}" = off ] && exit 0
fh="${FORGE_HOME:-$(cd "$(dirname "$0")/../../.." && pwd)}"
[ -f "$fh/scripts/_review_state.sh" ] && command -v python3 >/dev/null 2>&1 || exit 0
input="$(cat)"
cwd="$(printf '%s' "$input" | python3 -I -c 'import json,sys
try: print(json.load(sys.stdin).get("cwd",""))
except Exception: pass' 2>/dev/null)"
[ -d "$cwd" ] && cd "$cwd" 2>/dev/null && top="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
# shellcheck source=scripts/_state.sh
. "$fh/scripts/_state.sh"
# shellcheck source=scripts/_review_state.sh
. "$fh/scripts/_review_state.sh"
if [ -z "${FORGE_REVIEW_DIR:-}" ]; then state_dirs 2>/dev/null || exit 0; fi
root="$(review_root)"; mkdir -p "$root" 2>/dev/null || exit 0
printf '%s' "$input" | python3 -I -c '
import json, os, re, shlex, sys, time
log, top, cwd = sys.argv[1:4]
try: d = json.load(sys.stdin)
except Exception: sys.exit(0)
tool = d.get("tool_name", ""); i = d.get("tool_input") or {}; out = []
def rel(p):
    p = os.path.realpath(os.path.join(cwd, p)); t = os.path.realpath(top)
    return p[len(t) + 1:] if p.startswith(t + "/") else None
if tool == "Read": out = [("read", rel(str(i.get("file_path", ""))) or "-")]
elif tool in ("Grep", "Glob"): out = [("search", "-")]
elif tool in ("Edit", "Write", "NotebookEdit", "MultiEdit"): out = [("edit", rel(str(i.get("file_path") or i.get("notebook_path") or "")) or "-")]
elif tool == "Bash":
    for part in re.split(r"&&|\|\||[;|\n]", str(i.get("command", ""))):
        try: w = shlex.split(part)
        except ValueError: w = part.split()
        if not w: continue
        cmd = os.path.basename(w[0]); a = w[1:]
        if cmd in ("git-safe.sh", "git") and a and a[0] in ("diff", "show"):
            flags = [x for x in a if x.startswith("-") and x != "--"]
            if any(re.match(r"--(stat|shortstat|numstat|name-only|name-status|summary|dirstat|quiet)", x) for x in flags) or "-s" in flags: continue
            paths = []
            for x in a[1:]:
                if x.startswith("-") or ".." in x: continue
                p = x.split(":", 1)[1] if ":" in x else x
                r = rel(os.path.join(top, p)) if ":" in x else rel(p)
                if ":" in x or os.path.exists(os.path.join(cwd, p)) or "--" in a and a.index(x) > a.index("--"): paths.append(r or "-")
            out += [("read", p) for p in paths] or [("read", "*")]
        elif cmd in ("cat", "sed", "head", "tail", "nl"):
            out += [("read", rel(x) or "-") for x in a if not x.startswith("-") and os.path.isfile(os.path.join(cwd, x))]
        elif cmd in ("grep", "rg", "find") or cmd == "git-safe.sh" and a[:1] == ["grep"] or cmd == "git" and a[:1] == ["grep"]: out.append(("search", "-"))
    if not out: out = [("run", "-")]
if not out: sys.exit(0)
sid = re.sub(r"[^A-Za-z0-9-]", "", str(d.get("session_id", "")))[:36] or "-"
now = int(time.time())
with open(log, "a") as f:
    for k, p in out: f.write("%d\t%s\t%s\t%s\n" % (now, sid, k, re.sub(r"[\t\n]", " ", p)))
if os.path.getsize(log) > 600000:   # keep the newest part
    keep = open(log).readlines()[-3000:]; open(log + ".tmp", "w").writelines(keep); os.replace(log + ".tmp", log)
' "$root/files-read" "$top" "$PWD" 2>/dev/null
exit 0
