#!/usr/bin/env bash
# work-item-links.sh - sort the links in a ticket / work item into the sources spec-builder needs:
# PRD, design, tech spec, other. Every link is listed (custom fields and comments included), so
# nothing in the ticket is missed; a link that cannot be read becomes a question, never a guess.
#
# Usage: work-item-links.sh <file | -> [--check]
#        work-item-links.sh --azure <work-item-id> [--check]   (inside an Azure DevOps clone)
#   <file | ->  the ticket text, HTML or JSON as exported or pasted
#   --azure ID  read the work item (fields, relations, comments) with the token pr-threads.sh uses;
#               $FORGE_AZURE_API overrides the API root (tests)
#   --check     also try each link with one HEAD request (no body is fetched, nothing is sent but
#               the request); a failure or an HTTP status of 400 or more is flagged unreadable.
#               Without it, links are listed as "not checked".
# Prints Markdown for skills/spec-builder.md Step 1: one section per kind, then the questions.
# Classification is by the link's host and path, then the words before it on its line. Read-only. Needs python3.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
[ "$#" -ge 1 ] || { sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "needs python3" >&2; exit 2; }
check=0; src=""; az=""
while [ $# -gt 0 ]; do
  case "$1" in
    --check) check=1; shift ;;
    --azure) az="${2:-}"; shift 2 ;;
    *) src="$1"; shift ;;
  esac
done
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
if [ -n "$az" ]; then
  case "$az" in ''|*[!0-9]*) echo "work item id expected" >&2; exit 2 ;; esac
  ident="$(FORGE_THREADS_PARSE_ONLY=1 "$here/scripts/pr-threads.sh" 1 2>&1)" || { echo "$ident" >&2; exit 4; }
  pat="${FORGE_AZURE_PAT:-}"; [ -n "$pat" ] || pat="$(security find-generic-password -s forge-azure-pat -w 2>/dev/null || true)"
  [ -n "$pat" ] || { echo "no token: set FORGE_AZURE_PAT (see pr-threads.sh)" >&2; exit 3; }
  org="${ident%%/*}"; rest="${ident#*/}"; proj="${rest%%/*}"
  enc() { python3 -I -c 'import sys,urllib.parse;print(urllib.parse.quote(urllib.parse.unquote(sys.argv[1]),safe=""))' "$1"; }
  api="${FORGE_AZURE_API:-https://dev.azure.com/$(enc "$org")}/$(enc "$proj")/_apis/wit/workItems/$az"
  get() { printf 'user = ":%s"\n' "$pat" | curl -sS --fail -K - -H 'Accept: application/json' "$1" -o "$2" 2>"$TD/err"; }
  get "$api?\$expand=relations&api-version=7.1" "$TD/wi.json" || { echo "cannot read work item $az: $(head -c 200 "$TD/err")" >&2; exit 4; }
  get "$api/comments?api-version=7.1-preview.4" "$TD/c.json" 2>/dev/null || echo '{}' > "$TD/c.json"
  cat "$TD/wi.json" "$TD/c.json" > "$TD/in.txt"
elif [ "$src" = "-" ] || [ -z "$src" ]; then cat > "$TD/in.txt"
else cat "$src" > "$TD/in.txt" 2>/dev/null || { echo "cannot read $src" >&2; exit 2; }; fi

FORGE_LINK_CHECK="$check" python3 -I - "$TD/in.txt" <<'PY'
import html, json, os, re, sys, urllib.request
raw = open(sys.argv[1], encoding="utf-8", errors="replace").read()
orig = raw; capped = [False]
def flatten(o, key, out, depth=0):
    # one line per string value, "key: value", so a link's context is its own field
    if depth > 50:
        capped[0] = True; out.append("%s: (nested too deep; not read)" % key); return
    if isinstance(o, dict):
        if isinstance(o.get("url"), str) and isinstance(o.get("attributes"), dict):
            a = o["attributes"]
            out.append("%s %s %s: %s" % (o.get("rel", ""), a.get("name", ""), a.get("comment", ""), o["url"]))
        for k, v in o.items():
            if k != "_links":
                flatten(v, k, out, depth + 1)
    elif isinstance(o, list):
        for v in o:
            flatten(v, key, out, depth + 1)
    elif isinstance(o, str):
        out.append("%s: %s" % (key, re.sub(r"<(br|/p|/div|/li)[^>]*>", "\n", o)))
docs, pos, dec = [], 0, json.JSONDecoder()
while True:
    while pos < len(raw) and raw[pos].isspace():
        pos += 1
    if pos >= len(raw):
        break
    try:
        o, pos = dec.raw_decode(raw, pos)
        docs.append(o)
    except (ValueError, RecursionError):
        docs = None
        break
if docs:
    lines = []
    for o in docs:
        flatten(o, "", lines)
    raw = "\n".join(lines)
text = html.unescape(raw).replace("\\/", "/")
# links below the depth cap are still listed, classified by themselves
if docs and capped[0]:
    text += "\n" + "\n".join(": " + u for u in re.findall(r"https?://[^\s\"'<>()\[\]{}\\,]+", html.unescape(orig).replace("\\/", "/")))
check = os.environ.get("FORGE_LINK_CHECK") == "1"
URL = re.compile(r"https?://[^\s\"'<>()\[\]{}\\,]+")
KINDS = [
    ("PRD", r"\b(prd|product requirements?|requirements?|brd|user stor(y|ies)|acceptance criteria|business case)\b|/prd\b"),
    ("Design", r"figma\.com|sketch\.com|zeplin\.io|miro\.com|invisionapp\.com|framer\.com|\b(design|mock-?ups?|wireframes?|prototype|ux|ui spec)\b"),
    ("Tech spec", r"\b(tech(nical)?[ -]?spec|rfc|adr|architecture|design doc|api (spec|doc|contract)|openapi|swagger|sequence diagram)\b|swagger|openapi|/api-docs|\.ya?ml\b"),
]
seen = []; found = {}
for m in URL.finditer(text):
    u = m.group(0).rstrip(".;:")
    if u in found:
        continue
    # skip the API's links to itself; keep attachments (a PRD is often an attached file)
    if "/_apis/" in u and "/_apis/wit/attachments/" not in u:
        continue
    # the words before the link on its own line (a label or field name), tags removed
    ls = text.rfind("\n", 0, m.start()) + 1
    ctx = re.sub(r"<[^>]*>", " ", text[ls:m.start()]).lower()[-120:]
    kind = next((k for k, rx in KINDS if re.search(rx, u.lower())), None)
    if kind is None:
        kind = next((k for k, rx in KINDS if re.search(rx, ctx)), "Other")
    found[u] = kind; seen.append(u)

def readable(u):
    try:
        req = urllib.request.Request(u, method="HEAD", headers={"User-Agent": "forge-guide-link-check"})
        with urllib.request.urlopen(req, timeout=10) as r:
            return r.status < 400, str(r.status)
    except urllib.error.HTTPError as e:
        return e.code < 400, str(e.code)
    except Exception as e:
        return False, type(e).__name__

status = {}; questions = []
for u in seen:
    if check:
        ok, why = readable(u)
        status[u] = "readable" if ok else "UNREADABLE (%s)" % why
        if not ok:
            questions.append("[NEEDS CLARIFICATION] %s link %s cannot be read (%s): paste its content or give access." % (found[u], u, why))
    else:
        status[u] = "not checked"
print("## Sources found in the work item (%d links)\n" % len(seen))
for k in ["PRD", "Design", "Tech spec", "Other"]:
    us = [u for u in seen if found[u] == k]
    print("### %s" % k)
    print("\n".join("- %s - %s" % (u, status[u]) for u in us) if us else "- none found")
    print()
missing = [k for k in ["PRD", "Design", "Tech spec"] if not any(found[u] == k for u in seen)]
for k in missing:
    questions.append("[NEEDS CLARIFICATION] No %s link in the work item: paste one, or confirm there is none." % k)
print("## Questions for the batched round\n")
print("\n".join("- " + q for q in questions) if questions else "- none")
PY
