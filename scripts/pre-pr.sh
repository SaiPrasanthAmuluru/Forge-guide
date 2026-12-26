#!/usr/bin/env bash
# pre-pr.sh - what a reviewer or CI would send back, checked on your own change before the pull request.
#
# Usage: scripts/pre-pr.sh <base> [head]      a range (head defaults to HEAD)
#        scripts/pre-pr.sh --local            uncommitted work, new files included
#        add --coverage <file> [--min N]      an lcov file, the JSON of a coverage archive, or a result
#                                             bundle (.xcresult, read with xcrun); --min fails under N%  # forge-allow
# 1. New tests: each added test file is in a target, and in a test plan where there are any
#    (scripts/probes/<stack>.sh knows the project format; without a probe it says "not checked").
# 2. Documents: a document that still names a type or file the change removed fails; one that names a
#    changed type and was not touched is listed to look at.
# 3. Languages: a text key added to one language file must be in every language of that file.
# 4. Diff coverage, only with --coverage: added lines that ran, of those that can run.
# It runs no build and no test. Exit: 0 pass, 1 something to fix, 2 cannot check. Read-only.
# Bash 3.2 / BSD safe; needs python3.
set -u
here="$(cd "$(dirname "$0")/.." && pwd)"
base=""; head=""; loc=0; cov=""; min=""
while [ $# -gt 0 ]; do case "$1" in
  --local) loc=1; shift ;;
  --coverage) cov="${2:-}"; [ -e "$cov" ] || { echo "pre-pr: no coverage file '$cov'" >&2; exit 2; }; cov="$(cd "$(dirname "$cov")" && pwd)/$(basename "$cov")"; shift 2 ;;
  --min) min="${2:-}"; case "$min" in ''|*[!0-9]*) echo "pre-pr: --min needs a whole number" >&2; exit 2 ;; esac; shift 2 ;;
  -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  -*) echo "pre-pr: unknown option $1" >&2; exit 2 ;;
  *) if [ -z "$base" ]; then base="$1"; else head="$1"; fi; shift ;; esac; done
[ "$loc" = 1 ] || [ -n "$base" ] || { sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "pre-pr: needs python3" >&2; exit 2; }
top="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "Run this inside the project's git checkout." >&2; exit 2; }
cd "$top" || exit 2
if [ "$loc" = 1 ]; then base="$(git rev-parse HEAD)"; head=""; else
  head="${head:-HEAD}"; git rev-parse -q --verify "$head^{commit}" >/dev/null || { echo "pre-pr: no commit '$head'" >&2; exit 2; }
  base="$(git merge-base "$base" "$head" 2>/dev/null)" || { echo "pre-pr: no common commit for that range" >&2; exit 2; }; fi
TD="$(mktemp -d)"; trap 'rm -rf "$TD"' EXIT
if [ -d "$cov" ]; then xcrun xccov view --archive --json "$cov" > "$TD/cov" 2>/dev/null || { echo "pre-pr: cannot read the result bundle $cov" >&2; exit 2; }; cov="$TD/cov"; fi  # forge-allow
# shellcheck source=scripts/_excludes.sh
. "$here/scripts/_excludes.sh"
# shellcheck disable=SC2086
{ git diff --name-only --diff-filter=A "$base" $head; [ "$loc" = 0 ] || git ls-files -o --exclude-standard; } > "$TD/added"
exts="$(sed -n 's/.*\.\([A-Za-z0-9]*\)$/\1/p' "$TD/added" | tr '[:upper:]' '[:lower:]' | sort -u)"
: > "$TD/tests"; : > "$TD/probed"
for e in $exts; do [ -f "$here/scripts/probes/$e.sh" ] || continue
  echo "$e" >> "$TD/probed"; bash "$here/scripts/probes/$e.sh" --new-tests "$TD/added" >> "$TD/tests" 2>/dev/null; done
python3 -I - "$base" "$head" "$TD" "$VENDOR" "$cov" "$min" <<'PY'
import collections, json, os, re, subprocess, sys, xml.etree.ElementTree as ET
base, head, td, vendor, cov, least = sys.argv[1:7]
def git(*a):
    return subprocess.run(["git", "-c", "core.quotepath=off"] + list(a), capture_output=True).stdout
def names(*a): return [x for x in git(*a).decode("utf-8", "replace").split("\0") if x]
def raw(rev, p):   # rev "" is the working tree
    if rev: return git("show", "%s:%s" % (rev, p))
    try: return open(p, "rb").read()
    except OSError: return b""
def text(rev, p):
    b = raw(rev, p)
    if b[:2] in (b"\xff\xfe", b"\xfe\xff"): return b.decode("utf-16", "replace")
    return b.decode("utf-8", "replace")
rng = [base] + ([head] if head else [])
new = [] if head else names("ls-files", "-z", "-o", "--exclude-standard")
changed = set(names("diff", "--no-renames", "--name-only", "-z", *rng) + new)
gone = set(names("diff", "--no-renames", "--name-only", "-z", "--diff-filter=D", *rng))
tree = [f for f in (names("ls-tree", "-r", "-z", "--name-only", head) if head else names("ls-files", "-z") + new) if f not in gone and not re.search(vendor, f)]
changed = {f for f in changed if not re.search(vendor, f)}
fails = 0
def show(ok, name, lines, cap=12):
    global fails
    fails += ok == "FAIL"
    print("%-11s %s" % (ok, name))
    for l in lines[:cap]: print("              " + l)
    if len(lines) > cap: print("              and %d more" % (len(lines) - cap))

# 1. new tests
added = [l.strip() for l in open(td + "/added")]
tests = [f for f in added if not re.search(r"\.(md|mdx|rst|adoc|txt|json)$", f) and re.search(r"(Tests?|Spec|[._-]test|[._-]spec|_test)\.\w+$|(^|/)test_[^/]*\.py$", f)]
flagged = [l.strip() for l in open(td + "/tests") if l.strip()]
probed = set(open(td + "/probed").read().split())
bad = [l for l in flagged if "not checked" not in l]
unk = [l for l in flagged if "not checked" in l] + ["%s: no probe for this stack (scripts/probes/)" % f for f in tests if f.rsplit(".", 1)[-1].lower() not in probed]
if bad: show("FAIL", "new tests that never run", bad)
if unk: show("not checked", "new tests", unk)
if not bad and not unk: show("ok", "new tests (%d added)" % len(tests), [])

# 2. documents
DOC = re.compile(r"\.(md|mdx|rst|adoc)$", re.I); LOG = re.compile(r"(^|/)(changelog|history|releases?)[^/]*$", re.I)
DECL = re.compile(r"^[ \t]*(?:(?:export|default|public|private|internal|open|final|abstract|sealed|data|static|indirect|pub(?:\([^)]*\))?|@\w+)[ \t]+)*(?:class|struct|enum|protocol|interface|actor|trait|type|typealias|object)[ \t]+([A-Za-z_]\w{3,})", re.M)
code = [f for f in changed if not DOC.search(f)]
was, now = set(), set()
for f in code:
    if re.search(r"\.(json|lock|svg|png|jpg|pbxproj|strings|xcstrings|xml|plist)$", f): continue  # forge-allow
    was |= set(DECL.findall(text(base, f))); now |= set() if f in gone else set(DECL.findall(text(head, f)))
stems = {os.path.basename(f) for f in gone if not any(os.path.basename(t) == os.path.basename(f) for t in tree)}
dead = {n for n in was - now} | stems
live = now
hits = collections.defaultdict(set); look = collections.defaultdict(set)
for d in tree:
    if not DOC.search(d) or LOG.search(d): continue
    t = text(head, d); words = set(re.findall(r"[A-Za-z_]\w{3,}", t))
    # a one-word name such as Order counts only when the document writes it as code
    quoted = set(re.findall(r"[A-Za-z_]\w{3,}", " ".join(re.findall(r"`[^`\n]+`", t))))
    words = {w for w in words if w in quoted or re.search(r"[a-z0-9_][A-Z]|_", w)}
    for n in dead:
        if n in words or "." in n and re.search(r"(?<![\w.-])%s(?![\w-])" % re.escape(n), t): hits[d].add(n)
    if d not in changed:
        for n in live & words: look[d].add(n)
def rows(h): return ["%s: %s" % (d, ", ".join(sorted(h[d])[:6])) for d in sorted(h)]
if hits: show("FAIL", "documents that name something this change removed", rows(hits))
if look: show("look", "documents that name a changed type and were not touched", rows(look))
if not hits and not look: show("ok", "documents", [])

# 3. languages: {group: {language: keys}}
TAG = r"[a-z]{2,3}(?:[-_][A-Za-z0-9]{2,8})*"
def flat(o, pre=""):
    for k, v in o.items():
        if isinstance(v, dict): yield from flat(v, pre + k + ".")
        else: yield pre + k
def member(p):   # -> (group, language) or None
    m = re.search(r"^(.*?)([^/]+)\.lproj/([^/]+\.strings)$", p)  # forge-allow
    if m: return None if m.group(2) == "Base" else (m.group(1) + "*/" + m.group(3), m.group(2))
    m = re.search(r"^(.*?/?)values(?:-(b\+[\w+]+|[a-z]{2,3}(?:-r[A-Z]{2})?))?/([^/]+\.xml)$", p)
    if m: return m.group(1) + "values*/" + m.group(3), m.group(2) or "default"
    m = re.search(r"^(.*?(?:^|/)(?:locales?|i18n|lang|languages|translations|l10n)/)(%s)(\.json|/.+\.json)$" % TAG, p)
    if m: return m.group(1) + "*" + m.group(3), m.group(2)
def keys(p, t):
    try:
        if p.endswith(".strings"): return set(re.findall(r'^\s*"((?:[^"\\]|\\.)*)"\s*=', t, re.M))  # forge-allow
        if p.endswith(".xml"): return {e.get("name") for e in ET.fromstring(t.encode()) if e.tag in ("string", "plurals", "string-array") and e.get("translatable") != "false"} if t.strip() else set()
        return set(flat(json.loads(t))) if t.strip() else set()
    except Exception: return None
groups = collections.defaultdict(dict)
for p in tree:
    g = member(p)
    if g: groups[g[0]][g[1]] = p
miss, odd, seen = [], [], 0
for g, langs in sorted(groups.items()):
    touched = [p for p in langs.values() if p in changed]
    if not touched: continue
    have = {l: keys(p, text(head, p)) for l, p in langs.items()}
    odd += [langs[l] for l in have if have[l] is None]
    fresh = set()
    for p in touched:
        k = keys(p, text(head, p)); fresh |= (k or set()) - (keys(p, text(base, p)) or set())
    seen += len(fresh)
    for k in sorted(fresh):
        no = sorted(l for l in have if have[l] is not None and k not in have[l])
        if no: miss.append('%s "%s": not in %s' % (g, k[:60], ", ".join(no)))
for p in sorted(changed - gone):
    if not p.endswith(".xcstrings"): continue  # forge-allow
    try:
        c = json.loads(text(head, p)); old = json.loads(text(base, p) or "{}").get("strings", {})
    except ValueError: odd.append(p); continue
    s = c.get("strings", {}); src = c.get("sourceLanguage"); langs = {l for v in s.values() for l in v.get("localizations", {})} - {src}
    for k in sorted(set(s) - set(old)):
        seen += 1
        if s[k].get("shouldTranslate") is False: continue
        loc = s[k].get("localizations", {}); no = sorted(l for l in langs if l not in loc or loc[l].get("stringUnit", {}).get("state") == "new")
        if no: miss.append('%s "%s": not in %s' % (p, k[:60], ", ".join(no)))
if odd: show("not checked", "language files that cannot be read", odd)
if miss: show("FAIL", "new text missing in a language", miss)
elif not odd: show("ok", "languages (%d new keys)" % seen, [])

# 4. diff coverage
if cov:
    hitsby = collections.defaultdict(dict); t = open(cov, errors="replace").read()
    try:
        d = json.loads(t)
        for f, ls in d.items():
            for l in ls:
                if l.get("isExecutable"): hitsby[f][l["line"]] = l.get("executionCount", 0)
    except (ValueError, AttributeError, TypeError, KeyError):
        f = ""
        for l in t.splitlines():
            if l.startswith("SF:"): f = l[3:].strip()
            elif l.startswith("DA:"): n, c = l[3:].split(",")[:2]; hitsby[f][int(n)] = int(float(c))
    plus = collections.defaultdict(set); f = ""
    for l in git("diff", "-U0", "--no-color", "--no-ext-diff", *rng).decode("utf-8", "replace").splitlines():
        if l.startswith("+++ "): f = l[6:] if l.startswith("+++ b/") else ""
        m = re.match(r"@@ -\S+ \+(\d+)(?:,(\d+))? @@", l)
        if m and f: plus[f] |= set(range(int(m.group(1)), int(m.group(1)) + int(m.group(2) or 1)))
    for n in new: plus[n] = set(range(1, text("", n).count("\n") + 2))
    ran = total = 0; dark = []
    for f in sorted(plus):
        src = next((v for k, v in hitsby.items() if k == f or k.endswith("/" + f)), None)
        if src is None: continue
        can = plus[f] & set(src); no = sorted(n for n in can if not src[n]); total += len(can); ran += len(can) - len(no)
        if no: dark.append("%s: lines %s" % (f, ", ".join(map(str, no[:12])) + (" ..." if len(no) > 12 else "")))
    if not hitsby: show("not checked", "diff coverage: no line data in that file", [])
    elif not total: show("not checked", "diff coverage: none of the added lines are in that file", [])
    else:
        pc = 100.0 * ran / total
        show("FAIL" if least and pc < int(least) else "ok", "diff coverage %.0f%% (%d of %d added lines ran%s)" % (pc, ran, total, ", needs %s%%" % least if least else ""), dark)
else: print("not checked diff coverage (give --coverage <file>)")
print("\npre-pr: " + ("%d check(s) to fix." % fails if fails else "nothing to fix. Read the \"look\" and \"not checked\" lines yourself."))
sys.exit(1 if fails else 0)
PY
