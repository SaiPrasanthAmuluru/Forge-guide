#!/usr/bin/env bash
# new.sh - a fresh copy of the sample project for one coding run. Usage: new.sh <B-01..B-04> <new folder>
# The task text is in tasks/<id>.md; score the result with score.py. Writes only the new folder.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"; [ "$#" = 2 ] && [ -f "$here/tasks/$1.md" ] && [ ! -e "$2" ] || { sed -n '2,3p' "$0"; exit 2; }
mkdir -p "$2"; cp -R "$here/base/." "$2"; cd "$2"
git init -q -b main .; git config user.email eval@example.test; git config user.name eval; git config commit.gpgsign false
printf '__pycache__/\n' > .gitignore; git add .; git commit -qm "Library loans"
