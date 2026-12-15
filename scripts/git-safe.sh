#!/usr/bin/env bash
# git-safe.sh - read-only git for agents. Allowlist this script instead of `git diff:*` and friends:
# some git options write files or run programs (`--output=FILE`, `grep -O<cmd>`, external diff
# and textconv drivers), and a prefix rule like `Bash(git diff:*)` lets them through.
#
# Usage: scripts/git-safe.sh <diff|log|show|grep|range-diff|rev-parse|merge-base> [args...]
# - Only those subcommands. Arguments always follow the subcommand, so git's own global options
#   (`-c key=val`, `--exec-path`, `--config-env`) can never be passed.
# - Rejects options that write files or run commands, including git's accepted abbreviations
#   (`--out=x` means `--output=x`): --output, --open-files-in-pager / -O, --ext-diff, --textconv,
#   --exec, --upload-pack, --config-env, and --no-index; also any absolute, ~ or .. path, which
#   makes git diff read a file outside the repository even without --no-index (also as an
#   option value, `--x=/path`), and grep -f / --file, which read patterns from any file. Any short-option
#   bundle containing O (`-pO<file>`, `-iO<cmd>`) or an attached value that looks like a path.
# - Runs git with no pager, no external diff, no textconv, no fsmonitor.
# Exit 2 on a refused command, otherwise git's own exit code. Bash 3.2 / BSD safe.
set -u
refuse() { echo "git-safe: refused: $1" >&2; exit 2; }
sub="${1:-}"
case "$sub" in
  diff|log|show|grep|range-diff|rev-parse|merge-base) shift ;;
  *) refuse "subcommand '${sub:-<none>}' (allowed: diff log show grep range-diff rev-parse merge-base)" ;;
esac

banned="output open-files-in-pager ext-diff textconv exec upload-pack config-env"
# Paths outside the repository: git diff runs as --no-index on its own when one is given
# (`diff /dev/null /etc/hosts`), so refuse them by shape, whether before or after `--`.
# The same for a value attached to an option (`--name=/x`), and grep's pattern file (`-f<file>`,
# `--file=<file>`), which would read patterns from any file.
outside() { case "$1" in /*|~*|..|../*|*/..|*/../*) return 0 ;; esac; return 1; }
for a in "$@"; do
  case "$a" in
    --) ;;
    --*=*) outside "${a#*=}" && refuse "option value '$a' (outside the repository)" ;;
    -*) ;;
    *) outside "$a" && refuse "path '$a' (outside the repository)" ;;
  esac
  if [ "$sub" = grep ]; then
    case "$a" in
      --) ;;
      --*) n="${a#--}"; n="${n%%=*}"; fl="file"; case "$fl" in "$n"*) refuse "option '$a' (reads patterns from a file)" ;; esac ;;
      -[!-]*) case "$a" in *f*) refuse "option '$a' (reads patterns from a file)" ;; esac ;;
    esac
  fi
done
for a in "$@"; do
  case "$a" in
    --) break ;;
    --no-i*) # --no-index (or an abbreviation) reads any file outside the repository
      name="${a#--}"; name="${name%%=*}"
      ni=no-index; case "$ni" in "$name"*) refuse "option '$a' (matches --no-index: reads files outside the repository)" ;; esac
      continue ;;
    --no-*) continue ;;
    --?*)
      name="${a#--}"; name="${name%%=*}"
      [ "$name" = text ] && continue   # a real diff option, not an abbreviation of --textconv
      for b in $banned; do
        case "$b" in "$name"*) refuse "option '$a' (matches --$b)" ;; esac
      done ;;
    # Short options, bundled or not: -O takes a file (diff/log/show orderfile) or a pager command
    # (grep) wherever it sits in the bundle, and no attached value may look like a path.
    -[!-]*) case "$a" in -*O*) refuse "option '$a' (-O reads an orderfile or runs a pager)" ;; esac
            case "$a" in */*|*~*|*..*) refuse "option '$a' (an attached value that looks like a path)" ;; esac ;;
  esac
done

export GIT_PAGER=cat PAGER=cat
unset GIT_EXTERNAL_DIFF GIT_DIFF_OPTS
g() { exec git -c core.pager=cat -c core.fsmonitor=false --no-pager "$sub" "$@"; }
case "$sub" in
  diff|log|show|range-diff) g --no-ext-diff --no-textconv "$@" ;;
  grep) g --no-textconv "$@" ;;
  *) g "$@" ;;
esac
