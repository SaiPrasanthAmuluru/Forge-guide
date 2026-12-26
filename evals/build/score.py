#!/usr/bin/env python3
"""Run the hidden checks of a coding task on a checkout. Usage: score.py <B-01..B-04> <checkout>
Prints one line: hidden checks passed, the failed ones, whether the project's own tests pass, files and lines changed."""
import os, re, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
task, d = sys.argv[1], os.path.abspath(sys.argv[2])
env = dict(os.environ, PYTHONPATH=os.path.join(here, "hidden") + os.pathsep + d, PYTHONDONTWRITEBYTECODE="1")


def run(*a):
    p = subprocess.run(a, cwd=d, env=env, capture_output=True, text=True, timeout=60)
    return p.returncode, p.stdout + p.stderr


code = ("import runpy, sys, unittest; m = runpy.run_path(sys.argv[1]); "
        "unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(m['T']))")
_, out = run(sys.executable, "-c", code, os.path.join(here, "hidden", task + ".py"))
total = int((re.findall(r"Ran (\d+) test", out) or ["0"])[0])
bad = sorted(set(re.findall(r"^(?:FAIL|ERROR): (test_\w+)", out, re.M)))
own, _ = run(sys.executable, "-m", "unittest")
run("git", "add", "-AN", ".")
_, stat = run("git", "diff", "main", "--numstat", "--", ".", ":!.forge")
rows = [r.split("\t") for r in stat.splitlines() if r.count("\t") == 2 and "__pycache__" not in r]
code = [r for r in rows if r[2].startswith("library/")]
print("%s %d/%d failed=%s own_tests=%s files=%d code_lines=+%d/-%d tests_lines=+%d" % (
    task, total - len(bad), total, ",".join(bad) or "-", "ok" if own == 0 else "FAIL", len(rows),
    sum(int(r[0]) for r in code), sum(int(r[1]) for r in code), sum(int(r[0]) for r in rows if r[2].startswith("tests/"))))
