#!/usr/bin/env bash
# review-post-ado.sh - post a finished review on an Azure DevOps pull request, the way
# review-post.sh does on GitHub: each finding on a changed line becomes a thread on that file and
# right-side line of the latest iteration; everything else goes in one summary thread.
# It never votes and never resolves or closes a reviewer's thread.
#
# Usage (inside the clone): review-post-ado.sh <review.md> <pr-number> <head-sha> [--dry-run]
#   --dry-run  print the plan (JSON) and post nothing
# Token, first found wins: $FORGE_AZURE_PAT, the macOS Keychain item "forge-azure-pat", or
# $SYSTEM_ACCESSTOKEN in a pipeline. Needs "Code (Read & write)". Organisation, project and
# repository come from the `origin` URL (as in pr-threads.sh); $FORGE_AZURE_API overrides the
# API root (tests). Needs python3 and git; base and head commits must be in the clone.
#
# Order: read the PR (exit 3 if its head is not <head-sha>), build and validate the whole plan,
# then post in order and stop at the first failure, printing what was posted and `failedAt`.
# The head is read again before the summary. Findings use the same forms and end marker as
# review-post.sh; each thread carries `<!-- forge-review:finding id=... -->` and a repost
# updates that comment instead of adding a thread. The summary thread is created closed only when
# verdict-check.sh passes and the verdict is Approve or No blocking findings (computed, never
# taken from the review text); otherwise it is active.
# Exit: 0 posted, 1 a call failed, 2 usage or invalid plan, 3 head moved, 4 cannot read the PR.
# Bash 3.2 / BSD safe.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
[ "$#" -ge 3 ] || { sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
rev="$1"; pr="$2"; sha="$3"; dry=0; [ "${4:-}" = "--dry-run" ] && dry=1
case "$pr" in ''|*[!0-9]*) echo "PR number expected" >&2; exit 2 ;; esac
[ -f "$rev" ] || { echo "no such review file: $rev" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "needs python3" >&2; exit 2; }
ident="$(FORGE_THREADS_PARSE_ONLY=1 "$here/scripts/pr-threads.sh" "$pr" 2>&1)" || { echo "$ident" >&2; exit 4; }
tok="${FORGE_AZURE_PAT:-}"; scheme=basic
[ -n "$tok" ] || tok="$(security find-generic-password -s forge-azure-pat -w 2>/dev/null || true)"
[ -n "$tok" ] || { tok="${SYSTEM_ACCESSTOKEN:-}"; scheme=bearer; }
[ -n "$tok" ] || [ "$dry" = 1 ] || { echo "no token: set FORGE_AZURE_PAT (see pr-threads.sh) or run in a pipeline with SYSTEM_ACCESSTOKEN" >&2; exit 2; }

# Is the review's verdict a pass? Computed here, never read from the agent's text alone.
verdict_ok=0
if "$here/scripts/verdict-check.sh" "$rev" >/dev/null 2>&1; then
  v="$(sed -nE 's/^[*_[:space:]]*Verdict[*_]*:[*_[:space:]]*([^*_]*).*/\1/p' "$rev" | head -n 1 | tr 'A-Z' 'a-z')"
  case "$v" in approve*|"no blocking"*) case "$v" in "approve with"*) ;; *) verdict_ok=1 ;; esac ;; esac
fi

FORGE_ADO_TOKEN="$tok" FORGE_ADO_SCHEME="$scheme" exec python3 -I - "$rev" "$pr" "$sha" "$dry" "$ident" "$verdict_ok" <<'PY'
import hashlib, json, os, re, subprocess, sys, urllib.error, urllib.parse, urllib.request, base64

rev, pr, sha, dry, ident, verdict_ok = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1", sys.argv[5], sys.argv[6] == "1"
org, proj, repo = ident.strip().split("/", 2)
q = lambda s: urllib.parse.quote(urllib.parse.unquote(s), safe="")
root = os.environ.get("FORGE_AZURE_API") or "https://dev.azure.com/%s" % q(org)
base = "%s/%s/_apis/git/repositories/%s/pullRequests/%s" % (root.rstrip("/"), q(proj), q(repo), pr)
tok, scheme = os.environ.get("FORGE_ADO_TOKEN", ""), os.environ.get("FORGE_ADO_SCHEME", "basic")
auth = ("Bearer " + tok) if scheme == "bearer" else ("Basic " + base64.b64encode((":" + tok).encode()).decode())

class NoRedirect(urllib.request.HTTPRedirectHandler):
    # A redirect (e.g. to a sign-in page for a bad token) raises instead of being followed,
    # so the Authorization header never goes to another host.
    def redirect_request(self, *a, **k):
        return None
opener = urllib.request.build_opener(NoRedirect)

def fetch(url, method="GET", body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={"Authorization": auth, "Accept": "application/json", "Content-Type": "application/json"})
    with opener.open(req, timeout=60) as r:
        if r.status == 203:
            raise RuntimeError("HTTP 203: the token was not accepted (sign-in page returned)")
        txt = r.read().decode() or "{}"
    try:
        return json.loads(txt)
    except ValueError:
        raise RuntimeError("not an API reply (the token may have been rejected)")

def call(method, path, body=None):
    return fetch(base + path + ("&" if "?" in path else "?") + "api-version=7.1", method, body)

def die(code, msg):
    sys.stderr.write(msg.rstrip() + "\n"); sys.exit(code)

def head_now(when):
    try:
        p = call("GET", "")
    except Exception as e:
        die(4, "could not read PR %s (%s): %s" % (pr, when, str(e)[:200]))
    cur = (p.get("lastMergeSourceCommit") or {}).get("commitId", "")
    if cur != sha:
        die(3, "head moved (%s): the PR is at %s, the review is of %s; nothing more posted" % (when, cur or "?", sha))
    return p

# 1. The PR, its latest iteration and the change tracking ids of its files.
prj = head_now("before posting")
target = (prj.get("lastMergeTargetCommit") or {}).get("commitId", "")
try:
    its = call("GET", "/iterations").get("value", [])
    last = max(i["id"] for i in its) if its else 1
    ch = call("GET", "/iterations/%d/changes?$top=2000" % last).get("changeEntries", [])
except Exception as e:
    die(4, "could not read the PR iterations: %s" % str(e)[:200])
track = {}
for c in ch:
    p = ((c.get("item") or {}).get("path") or "").lstrip("/")
    if p and c.get("changeTrackingId") is not None:
        track[p] = c["changeTrackingId"]

# 2. Right-side lines of each changed file (hunk lines, as GitHub accepts), from the local clone.
lines = {}
if target:
    mb = subprocess.run(["git", "merge-base", target, sha], capture_output=True, text=True).stdout.strip()
    d = subprocess.run(["git", "-c", "core.pager=cat", "diff", "--no-ext-diff", "--no-textconv", "-U3", mb or target, sha], capture_output=True, text=True)
    if d.returncode != 0:
        die(4, "base or head commit not in the clone (git fetch first): " + d.stderr[:200])
    f = None; ln = 0
    for l in d.stdout.splitlines():
        if l.startswith("+++ "):
            f = l[6:] if l.startswith("+++ b/") else None; continue
        m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)", l)
        if m:
            ln = int(m.group(1)); continue
        if f is None or l.startswith("-") or l.startswith("\\") or l.startswith("diff ") or l.startswith("index ") or l.startswith("--- "):
            continue
        lines.setdefault(f, set()).add(ln); ln += 1

# 3. Findings, with the same forms and end rules as review-post.sh.
text = open(rev, encoding="utf-8").read().splitlines()
SEV = r"(CRITICAL|HIGH|MEDIUM|LOW|NIT)"
LOC = re.compile(r"[A-Za-z0-9_./+@-]+:[0-9]+")
finds = []; cur = None; ended = False
def close(i):
    global cur
    if cur is not None and cur.get("last") is None:
        cur["last"] = i - 1
    cur = None
for i, l in enumerate(text):
    if ended:
        continue
    if l.startswith("<!-- forge:end-findings -->"):
        close(i); ended = True; continue
    if re.match(r"^##? ", l) or re.match(r"^[*_]*Verdict[*_]*:", l) or l.startswith("<!-- forge-review-json"):
        close(i); continue
    m = re.match(r"^### \[" + SEV + r"\] (.*)$", l)
    if m:
        close(i); rest = m.group(2); lm = LOC.search(rest.split(" - ", 1)[1] if " - " in rest else rest) or LOC.search(l)
        title = re.sub(r" - [^ ]*:[0-9].*$", "", rest)
        cur = {"sev": m.group(1), "loc": lm.group(0) if lm else "", "title": title, "first": i, "last": None, "kind": "h"}
        finds.append(cur); continue
    m = re.match(r"^\[" + SEV + r"\] ", l)
    if m:
        close(i); lm = LOC.search(l)
        if lm:
            t = re.sub(r" ->.*$", "", re.sub(r"^\[[A-Z]+\] [^ ]* - ", "", l))
            finds.append({"sev": m.group(1), "loc": lm.group(0), "title": t, "first": i, "last": i, "kind": "o"})
close(len(text))

plan = {"pr": int(pr), "head": sha, "iteration": last, "threads": [], "unanchored": [], "summary": None}
drop = set()
for fd in finds:
    if not fd["loc"]:
        plan["unanchored"].append("%s (no location)" % fd["sev"]); continue
    p, ln = fd["loc"].rsplit(":", 1); ln = int(ln)
    real = p if p in track else None
    if real is None:
        ends = [k for k in track if k.endswith("/" + p)]
        real = ends[0] if len(ends) == 1 else None
    if real is None or ln not in lines.get(real, set()):
        plan["unanchored"].append("%s %s:%d" % (fd["sev"], p, ln)); continue
    if fd["kind"] == "h":
        body = "**%s** - %s\n%s" % (fd["sev"], fd["title"], "\n".join(text[fd["first"] + 1: fd["last"] + 1]).strip())
    else:
        body = "**%s**\n%s" % (fd["sev"], re.sub(r"^\[[A-Z]+\] [^ ]* - ", "", text[fd["first"]]))
    fid = hashlib.sha1(("%s\n%d\n%s" % (real, ln, fd["title"].lower())).encode()).hexdigest()[:16]
    body += "\n\n<!-- forge-review:finding id=%s -->" % fid
    plan["threads"].append({"id": fid, "path": real, "line": ln, "sev": fd["sev"], "content": body,
                            "changeTrackingId": track[real]})
    drop.update(range(fd["first"], fd["last"] + 1))
out = []; said = False
for i, l in enumerate(text):
    if i in drop:
        if not said:
            out.append("_%d finding(s) are posted as threads on their lines in the diff._\n" % len(plan["threads"])); said = True
        continue
    out.append(l)
plan["summary"] = {"status": "closed" if verdict_ok else "active",
                   "content": "\n".join(out).rstrip() + "\n\n<!-- forge-review sha=%s -->\n" % sha}

# 4. Validate the whole plan before anything is posted.
bad = []
for t in plan["threads"]:
    if not t["content"].strip() or len(t["content"]) > 150000 or t["line"] < 1:
        bad.append("%s:%d" % (t["path"], t["line"]))
if not plan["summary"]["content"].strip() or len(plan["summary"]["content"]) > 150000:
    bad.append("summary")
if bad:
    die(2, "invalid plan, nothing posted: " + ", ".join(bad))
if dry:
    print(json.dumps(plan, indent=2)); sys.exit(0)

# 5. Existing Forge threads (by finding id), then post in order and stop at the first failure.
# Candidates per finding id, the token's own comments first: a quoted marker in someone else's
# comment (or a deleted thread) must not stop the update. A 403/404 moves on to the next one.
me = os.environ.get("FORGE_REVIEWER_ID", "")
if not me:
    try:
        me = (fetch(root.rstrip("/") + "/_apis/connectionData?api-version=7.1-preview.1").get("authenticatedUser") or {}).get("id") or ""
    except Exception:
        me = ""
existing = {}
try:
    for th in call("GET", "/threads").get("value", []):
        if th.get("isDeleted"):
            continue
        for c in th.get("comments", []):
            m = re.search(r"forge-review:finding id=([0-9a-z]+)", c.get("content") or "")
            if m and not c.get("isDeleted"):
                own = bool(me) and (c.get("author") or {}).get("id") == me
                existing.setdefault(m.group(1), []).append((0 if own else 1, th["id"], c["id"]))
except Exception as e:
    die(1, "could not read the PR threads: %s" % str(e)[:200])
for k in existing:
    existing[k].sort(key=lambda x: x[0])
class Skip(Exception):
    pass
def update(cands, content):
    for _, tid, cid in cands:
        try:
            call("PATCH", "/threads/%d/comments/%d" % (tid, cid), {"content": content})
            return tid
        except urllib.error.HTTPError as e:
            if e.code in (403, 404):
                continue
            raise
    raise Skip()
done = []
def fail(step, e):
    print(json.dumps({"posted": done, "failedAt": step, "error": str(e)[:300]}, indent=2))
    sys.exit(1)
for t in plan["threads"]:
    step = {"path": t["path"], "line": t["line"], "id": t["id"]}
    try:
        tid = None
        if t["id"] in existing:
            try:
                tid = update(existing[t["id"]], t["content"])
                done.append(dict(step, action="updated", thread=tid))
            except Skip:
                tid = None
        if tid is None:
            r = call("POST", "/threads", {
                "comments": [{"parentCommentId": 0, "content": t["content"], "commentType": 1}],
                "status": "active",
                "threadContext": {"filePath": "/" + t["path"],
                                  "rightFileStart": {"line": t["line"], "offset": 1},
                                  "rightFileEnd": {"line": t["line"], "offset": 1}},
                "pullRequestThreadContext": {"changeTrackingId": t["changeTrackingId"],
                                             "iterationContext": {"firstComparingIteration": 1, "secondComparingIteration": plan["iteration"]}}})
            done.append(dict(step, action="created", thread=r.get("id")))
    except Exception as e:
        fail(step, e)
head_now("before the summary")
try:
    r = call("POST", "/threads", {"comments": [{"parentCommentId": 0, "content": plan["summary"]["content"], "commentType": 1}],
                                  "status": plan["summary"]["status"]})
    done.append({"summary": True, "status": plan["summary"]["status"], "thread": r.get("id")})
except Exception as e:
    fail({"summary": True}, e)
print(json.dumps({"posted": done, "unanchored": plan["unanchored"]}, indent=2))
PY
