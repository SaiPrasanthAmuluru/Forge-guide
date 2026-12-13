#!/usr/bin/env bash
# openapi-op.sh - read one operation out of an OpenAPI (or Swagger 2) document, with its schema
# references expanded, so a spec or an API integration cites the real contract without the whole
# document being read.
#
# Usage: openapi-op.sh <file | url> list [filter]
#        openapi-op.sh <file | url> show <operationId | "METHOD /path">
#   <file | url>  JSON, or YAML when python3 has PyYAML. A URL is fetched once with curl (only the
#                 address the developer gave; $FORGE_OPENAPI_TOKEN is sent as a bearer token if set)
#                 and kept in <git dir>/forge/openapi/ so later lookups do not fetch again;
#                 --refresh fetches again.
#   list          one line per operation: METHOD /path  operationId  summary (filter: a substring)
#   show          the operation's parameters, request body and responses as JSON, with local
#                 "$ref"s ("#/...") expanded; a cycle or a ref deeper than 12 levels is left as
#                 {"$ref": ..., "note": "cycle" | "depth"}; a remote ref is left and listed;
#                 expansion stops after 20000 nodes (FORGE_OPENAPI_MAX_NODES) and says so.
# Read-only apart from the cache. Needs python3 (and curl for a URL). Exit 2 usage, 3 not found.
set -u
[ "$#" -ge 2 ] || { sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "needs python3" >&2; exit 2; }
src="$1"; shift; refresh=0
args=""; for a in "$@"; do [ "$a" = --refresh ] && refresh=1 && continue; args="$args$a
"; done
case "$src" in
  http://*|https://*)
    cd_="$(git rev-parse --git-dir 2>/dev/null || echo "${TMPDIR:-/tmp}")/forge/openapi"; mkdir -p "$cd_" || exit 2
    key="$(printf '%s' "$src" | git hash-object --stdin 2>/dev/null || printf '%s' "$src" | cksum | tr -d ' ')"
    f="$cd_/$key"
    if [ "$refresh" = 1 ] || [ ! -s "$f" ]; then
      if [ -n "${FORGE_OPENAPI_TOKEN:-}" ]; then
        printf 'header = "Authorization: Bearer %s"\n' "$FORGE_OPENAPI_TOKEN" | curl -sS --fail -L --max-time 30 -K - "$src" -o "$f.tmp" || { rm -f "$f.tmp"; echo "cannot fetch $src" >&2; exit 2; }
      else
        curl -sS --fail -L --max-time 30 "$src" -o "$f.tmp" || { rm -f "$f.tmp"; echo "cannot fetch $src" >&2; exit 2; }
      fi
      mv "$f.tmp" "$f"
    fi
    src="$f" ;;
esac
[ -r "$src" ] || { echo "cannot read $src" >&2; exit 2; }
FORGE_OA_ARGS="$args" python3 -I - "$src" <<'PY'
import json, os, sys
argv = [a for a in os.environ.get("FORGE_OA_ARGS", "").split("\n") if a]
raw = open(sys.argv[1], encoding="utf-8", errors="replace").read()
try:
    doc = json.loads(raw)
except ValueError:
    try:
        import yaml
    except ImportError:
        sys.exit("not JSON, and python3 has no PyYAML to read YAML: pip install pyyaml, or give the JSON form")
    doc = yaml.safe_load(raw)
if not isinstance(doc, dict) or not isinstance(doc.get("paths"), dict):
    sys.exit("no 'paths' object: not an OpenAPI or Swagger document")
METHODS = ["get", "put", "post", "delete", "options", "head", "patch", "trace"]
ops = []
for path, item in doc["paths"].items():
    if not isinstance(item, dict):
        continue
    for m in METHODS:
        if isinstance(item.get(m), dict):
            ops.append((m.upper(), path, item[m], item))
cmd = argv[0] if argv else ""
if cmd == "list":
    flt = (argv[1] if len(argv) > 1 else "").lower()
    for m, p, op, _ in ops:
        line = "%-7s %s  %s  %s" % (m, p, op.get("operationId", "-"), (op.get("summary") or "").strip())
        if flt in line.lower():
            print(line.rstrip())
    sys.exit(0)
if cmd != "show" or len(argv) < 2:
    sys.exit("usage: openapi-op.sh <file | url> list [filter] | show <operationId | \"METHOD /path\">")
want = argv[1].strip()
hit = [o for o in ops if o[2].get("operationId") == want]
if not hit and " " in want:
    wm, wp = want.split(None, 1)
    hit = [o for o in ops if o[0] == wm.upper() and o[1] == wp.strip()]
if not hit:
    print("no operation %r; try: list" % want, file=sys.stderr); sys.exit(3)
m, p, op, item = hit[0]
remote = set(); budget = [int(os.environ.get("FORGE_OPENAPI_MAX_NODES", "20000"))]
def resolve(ref):
    node = doc
    for part in ref[2:].split("/"):
        part = part.replace("~1", "/").replace("~0", "~")
        if isinstance(node, dict) and part in node:
            node = node[part]
        elif isinstance(node, list) and part.isdigit() and int(part) < len(node):
            node = node[int(part)]
        else:
            return None
    return node
def expand(n, stack):
    budget[0] -= 1
    if budget[0] < 0:
        return {"note": "expansion stopped: node limit reached"}
    if isinstance(n, list):
        return [expand(x, stack) for x in n]
    if not isinstance(n, dict):
        return n
    ref = n.get("$ref")
    if isinstance(ref, str):
        if not ref.startswith("#/"):
            remote.add(ref); return n
        if ref in stack:
            return {"$ref": ref, "note": "cycle"}
        if len(stack) >= 12:
            return {"$ref": ref, "note": "depth"}
        target = resolve(ref)
        if target is None:
            return {"$ref": ref, "note": "not found"}
        out = expand(target, stack + [ref])
        if isinstance(out, dict):
            out = dict(out); out.setdefault("x-forge-ref", ref)
        return out
    return {k: expand(v, stack) for k, v in n.items()}
params = list(item.get("parameters") or []) + list(op.get("parameters") or [])
result = {
    "operation": "%s %s" % (m, p),
    "operationId": op.get("operationId"),
    "summary": op.get("summary"),
    "parameters": expand(params, []),
    "requestBody": expand(op.get("requestBody"), []),
    "responses": expand(op.get("responses"), []),
    "security": op.get("security", doc.get("security")),
}
if remote:
    result["unresolvedRemoteRefs"] = sorted(remote)
if budget[0] < 0:
    result["truncated"] = "schema expansion stopped at the node limit (FORGE_OPENAPI_MAX_NODES)"
print(json.dumps({k: v for k, v in result.items() if v is not None}, indent=2, default=str))
PY
