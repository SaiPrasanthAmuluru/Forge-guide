#!/usr/bin/env bash
# tasks-check.sh - check a spec's tasks.md: every task names its files, what it waits for and a
# done-check; dependencies exist and have no cycle; a task ticked done has its dependencies done
# and every file it names changed. A spec.md whose status is draft or clarifying is a problem too.
# Prints the tasks ready to start and the done-checks to run.
#
# Usage: tasks-check.sh <spec dir> [--base <rev>]
#   Task line: - [ ] **T1** [S] <task> | verifies: <#> | files: a, b/ | after: T0 | done-check: `cmd`
#   "Changed" means in git diff <base> (default: the merge base with main/master, else HEAD)
#   plus uncommitted and untracked files. A folder entry (ending in /) counts any file under it.
# Read-only: it never runs a done-check. Exit 0 ok, 1 problems, 2 usage. Bash 3.2 / BSD safe.
set -u
[ "$#" -ge 1 ] || { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
dir="${1%/}"; shift; base=""
while [ $# -gt 0 ]; do case "$1" in --base) base="${2:-}"; shift 2 ;; *) echo "unknown option $1" >&2; exit 2 ;; esac; done
tf="$dir/tasks.md"; [ -f "$tf" ] || { echo "no tasks.md in $dir" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "needs python3" >&2; exit 2; }
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if [ -z "$base" ]; then
    for r in origin/main origin/master main master; do
      git rev-parse -q --verify "$r^{commit}" >/dev/null 2>&1 && base="$(git merge-base HEAD "$r" 2>/dev/null || true)" && [ -n "$base" ] && break
    done
  fi
  { [ -n "$base" ] && git diff --name-only "$base" 2>/dev/null; git diff --name-only HEAD 2>/dev/null
    git ls-files --others --exclude-standard; } | sort -u > "$TD/changed"
else : > "$TD/changed"; fi
python3 -I - "$tf" "$TD/changed" "$dir/spec.md" <<'PY'
import re, sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
changed = [l for l in open(sys.argv[2]).read().splitlines() if l]
TASK = re.compile(r"^\s*- \[([ xX])\]\s+\*\*(T[0-9]+)\*\*\s*(.*)$")
tasks = {}; order = []; problems = []
# the plan starts after the developer has seen the spec: not from a draft, not with open questions
try: spec = open(sys.argv[3], encoding="utf-8").read()
except OSError: spec = ""
st = re.search(r"^\*\*Status:\*\*\s*(draft|clarifying)\s*$", spec, re.M)
if st: problems.append("spec.md is still %s: show it to the developer, and set it to ready on their yes, before planning tasks" % st.group(1))
for n, l in enumerate(lines, 1):
    m = TASK.match(l)
    if not m:
        continue
    done, tid, rest = m.group(1) in "xX", m.group(2), m.group(3)
    if tid in tasks:
        problems.append("line %d: %s appears twice" % (n, tid)); continue
    # split only before a known key, so a pipe inside a done-check command stays in it
    parts = [p.strip() for p in re.split(r" \| (?=(?:verifies|files|after|done-check):)", rest)]
    f = {}
    for p in parts[1:]:
        k, _, v = p.partition(":")
        f[k.strip().lower()] = v.strip()
    t = {"done": done, "title": parts[0], "line": n, "f": f}
    if re.search(r"<[^<>`\s][^<>`]*>", re.sub(r"`[^`]*`", "", l)):
        problems.append("line %d: %s still has a <placeholder>" % (n, tid))
    for k in ("files", "after", "done-check"):
        if not f.get(k):
            problems.append("line %d: %s has no %s:" % (n, tid, k))
    t["files"] = [x.strip() for x in f.get("files", "").split(",") if x.strip()]
    t["after"] = [x for x in re.split(r"[,\s]+", f.get("after", "")) if x and x != "-"]
    tasks[tid] = t; order.append(tid)
if not tasks:
    print("tasks.md: no task lines (- [ ] **T1** ...)"); sys.exit(1)
for tid in order:
    for d in tasks[tid]["after"]:
        if d not in tasks:
            problems.append("%s waits for %s, which is not a task" % (tid, d))
# cycles (depth-first, colours)
state = {}
def visit(t, path):
    state[t] = 1
    for d in tasks[t]["after"]:
        if d not in tasks: continue
        if state.get(d) == 1:
            problems.append("dependency cycle: %s" % " -> ".join(path + [d])); continue
        if not state.get(d): visit(d, path + [d])
    state[t] = 2
for tid in order:
    if not state.get(tid): visit(tid, [tid])
def touched(entry):
    e = entry.strip("`").lstrip("./")
    if e.endswith("/"):
        return any(c.startswith(e) for c in changed)
    return e in changed
for tid in order:
    t = tasks[tid]
    if not t["done"]: continue
    for d in t["after"]:
        if d in tasks and not tasks[d]["done"]:
            problems.append("%s is ticked done but %s, which it waits for, is not" % (tid, d))
    miss = [x for x in t["files"] if not touched(x)]
    if miss:
        problems.append("%s is ticked done but these files did not change: %s" % (tid, ", ".join(miss)))
done = sum(1 for t in tasks.values() if t["done"])
print("== tasks-check: %s ==" % sys.argv[1])
print("  tasks: %d, done: %d" % (len(tasks), done))
ready = [tid for tid in order if not tasks[tid]["done"] and all(tasks.get(d, {"done": False})["done"] for d in tasks[tid]["after"])]
if ready:
    print("  ready now: " + ", ".join(ready) + (" (can run in parallel)" if len(ready) > 1 else ""))
checks = [(tid, tasks[tid]["f"].get("done-check", "")) for tid in order if tasks[tid]["done"]]
if checks:
    print("  done-checks for the developer to run or look at:")
    for tid, c in checks:
        print("    %s: %s" % (tid, c or "(none)"))
for p in problems:
    print("  PROBLEM: " + p)
print("  " + ("NOT OK - fix the problems above." if problems else "ok"))
sys.exit(1 if problems else 0)
PY
