#!/usr/bin/env bash
# Swift / Xcode extras for map-probe.sh. Expects FORGE_ROOT and FORGE_TMP (file lists).
# Paths and names only. To support another stack, add scripts/probes/<stack>.sh the same way
# and a detection line in map-probe.sh.
set -u
# --new-tests <file with added test paths>: flag the ones that would never run. A test file runs when a
# test target compiles it (listed in its Sources phase, inside a folder synchronized with the target,
# or under a SwiftPM test target) and, where the project has test plans, a plan names that target.
if [ "${1:-}" = --new-tests ]; then
  command -v python3 >/dev/null 2>&1 || { echo "new tests: not checked (needs python3)"; exit 0; }
  python3 -I - "${2:-}" <<'PY'
import json, os, re, subprocess, sys
want = [l.strip() for l in open(sys.argv[1]) if re.search(r"(Tests?|Spec)\.swift$", l.strip())]
if not want: sys.exit(0)
files = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True).stdout.split("\n")
skip = re.compile(r"(^|/)(Pods|Carthage|\.build|DerivedData)/")
files = [f for f in files if f and not skip.search(f) and os.path.isfile(f)]
targets = {}   # target name -> (file names it compiles, folders synchronized with it)
def obj(t, i):
    m = re.search(r"^\s*%s\b[^=\n]*= \{(.*?)^\s*\};" % re.escape(i), t, re.S | re.M)
    m1 = re.search(r"^\s*%s\b[^=\n]*= \{(.*)\};\s*$" % re.escape(i), t, re.M)
    return m1.group(1) if m1 else (m.group(1) if m else "")
def ids(body, key):
    m = re.search(key + r" = \((.*?)\)", body, re.S)
    return re.findall(r"\b([0-9A-F]{24})\b", m.group(1)) if m else []
def val(body, key):
    m = re.search(r"\b" + key + r' = ("[^"]*"|[^;]*);', body); return m.group(1).strip('"') if m else ""
for p in [f for f in files if f.endswith(".pbxproj")]:
    t = open(p, errors="replace").read(); root = os.path.dirname(os.path.dirname(p))
    parent = {c: (g, b) for g, b in re.findall(r"^\s*([0-9A-F]{24})[^=\n]*= \{\s*isa = PBXGroup;(.*?)^\s*\};", t, re.S | re.M) for c in ids(b, "children")}
    def where(i):   # path of a group from its parents' paths
        out = val(obj(t, i), "path"); seen = set()
        while i in parent and i not in seen:
            seen.add(i); i, b = parent[i]; q = val(b, "path"); out = os.path.join(q, out) if q else out
        return os.path.normpath(os.path.join(root, out))
    for tid, b in re.findall(r"^\s*([0-9A-F]{24})[^=\n]*= \{\s*isa = PBXNativeTarget;(.*?)^\s*\};", t, re.S | re.M):
        names = set()
        for ph in ids(b, "buildPhases"):
            body = obj(t, ph)
            if "PBXSourcesBuildPhase" in body: names |= set(re.findall(r"/\* (\S+\.swift) in Sources \*/", body))
        targets[(p, val(b, "name"))] = (names, [where(i) for i in ids(b, "fileSystemSynchronizedGroups")])
plans = set(); nplans = 0
for f in files:
    if f.endswith(".xctestplan"):
        nplans += 1
        try: plans |= {x["target"]["name"] for x in json.load(open(f)).get("testTargets", []) if x.get("enabled", True)}
        except Exception: pass
packages = [os.path.dirname(f) for f in files if os.path.basename(f) == "Package.swift"]
for w in want:
    base = os.path.basename(w); hit = []; spm = False; inpkg = False
    for (p, n), (names, dirs) in targets.items():
        if base in names or any(w.startswith(d + "/") for d in dirs): hit.append(n)
    for d in packages:
        pre = d + "/" if d else ""; txt = open(os.path.join(d, "Package.swift")).read()
        if w.startswith(pre + "Tests/"): inpkg = True
        for body in txt.split(".testTarget(")[1:]:
            body = body.split("arget(")[0]; n = re.search(r'name:\s*"([^"]+)"', body); at = re.search(r'\bpath:\s*"([^"]+)"', body)
            at = at.group(1).strip("/") if at else "Tests/" + n.group(1) if n else ""
            if at and w.startswith(pre + at + "/"): spm = True
    if spm: continue
    if not hit and not targets and not inpkg: print("  %s: not checked, no project file in the checkout lists its targets" % w)
    elif not hit: print("  %s: in no target, so it never compiles or runs" % w)
    elif nplans and not plans & set(hit): print("  %s: target %s is in no enabled test plan entry" % (w, ", ".join(sorted(set(hit)))))
PY
  exit 0
fi
cd "${FORGE_ROOT:-.}" || exit 1
TMP="${FORGE_TMP:-}"
prod="$TMP/prod"; [ -f "$prod" ] || exit 0

echo "-- native targets (project.pbxproj):"
grep -E 'project\.pbxproj$' "$TMP/all" | while IFS= read -r p; do
  echo "  # $p"
  awk '/Begin PBXNativeTarget section/{s=1;next} /End PBXNativeTarget section/{s=0} s && /^[[:space:]]*name = /{gsub(/[;"]/,""); sub(/^[[:space:]]*name = /,""); print "    " $0}' "$p" | sort -u | head -n 30
done

echo "-- helper names in extensions of common types (isXxx / hasXxx / orEmpty ...):"
tr '\n' '\0' < "$prod" | xargs -0 grep -lE 'extension[[:space:]]+(Optional|String|Substring|Array|Collection|Sequence|Dictionary|Set|Date|Int|Int64|Double|Bool|URL|Data|UIView|UIColor|Color|View)\b' 2>/dev/null | head -n 15
tr '\n' '\0' < "$prod" | xargs -0 grep -hoE '(var|func)[[:space:]]+(is|has|orEmpty|safe|nonNil)[A-Za-z0-9_]*' 2>/dev/null | sed -E 's/^(var|func)[[:space:]]+//' | sort -u | head -n 50 | tr '\n' ' '; echo

echo "-- ownership / permission / current-user helpers (names, then where):"
tr '\n' '\0' < "$prod" | xargs -0 grep -hoE 'func[[:space:]]+(isOwn|isCurrentUser|isSelf|isMine|hasPrivilege|hasPermission|canManage|isLoggedIn)[A-Za-z0-9_]*' 2>/dev/null | sed -E 's/^func[[:space:]]+//' | sort -u | head -n 20 | tr '\n' ' '; echo
tr '\n' '\0' < "$prod" | xargs -0 grep -lE 'func[[:space:]]+(isOwn|isCurrentUser|isSelf|hasPrivilege|hasPermission)[A-Za-z0-9_]*' 2>/dev/null | head -n 8

echo "-- logging / flag usage (files using each):"
for pat in 'os_log|Logger\(' 'debugPrint\(' '[^a-zA-Z]print\(' 'FeatureFlag|isFeatureEnabled|RemoteConfig'; do
  printf '  /%s/: %s files\n' "$pat" "$(tr '\n' '\0' < "$prod" | xargs -0 grep -lE "$pat" 2>/dev/null | wc -l | tr -d ' ')"
done

echo "-- test folders and whether a project file mentions them (synchronized groups can show 'no' yet compile):"
sed -E 's|/[^/]*$||' "$TMP/tests" | sort -u | head -n 25 | while IFS= read -r d; do
  b="$(basename "$d")"; hit=no
  grep -E 'project\.pbxproj$' "$TMP/all" | tr '\n' '\0' | xargs -0 grep -lF "$b" 2>/dev/null | grep -q . && hit=yes
  echo "  $d  mentioned-in-pbxproj=$hit"
done

