#!/usr/bin/env bash
# tokens-now.sh - fresh tokens (input, cache writes, output) this Claude Code session and its subagents
# have used so far, read from the session's own transcript. Prints "<session id> <tokens>", or nothing
# when it is not run inside a session. scripts/ledger-append.sh and scripts/phase-log.sh take the
# difference between two readings, so no token number is ever typed by an agent. Needs python3.
set -u
id="${CLAUDE_CODE_SESSION_ID:-}"; case "$id" in ''|*[!A-Za-z0-9-]*) exit 0 ;; esac
command -v python3 >/dev/null 2>&1 || exit 0
python3 -I - "$id" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" <<'PY' 2>/dev/null
import glob, json, os, sys
sid, root = sys.argv[1:3]
main = glob.glob(os.path.join(root, "projects", "*", sid + ".jsonl"))
if not main: sys.exit(0)
use = {}   # one entry per message: a message is written once per content block
for f in main[:1] + glob.glob(os.path.join(main[0][:-6], "subagents", "agent-*.jsonl")):
    for line in open(f, encoding="utf-8", errors="replace"):
        if '"usage"' not in line: continue
        try: o = json.loads(line)
        except ValueError: continue
        m = o.get("message")
        if o.get("type") == "assistant" and isinstance(m, dict) and m.get("usage"):
            u = m["usage"]
            use[(f, m.get("id") or o.get("uuid"))] = sum(u.get(k) or 0 for k in ("input_tokens", "cache_creation_input_tokens", "output_tokens"))
print(sid, sum(use.values()))
PY
