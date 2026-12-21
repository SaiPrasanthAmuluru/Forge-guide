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
# - grep leaves out the folders in context/search-excludes.txt unless a path inside one is given, and
#   when it finds more than 200 lines prints the count per file first, then the first 60 lines.
#   "grep --full <args>" prints everything, from every folder.
# - Runs git with no pager, no external diff, no textconv, no fsmonitor.
# Exit 2 on a refused command, otherwise git's own exit code. Bash 3.2 / BSD safe.
set -u
refuse() { echo "git-safe: refused: $1" >&2; exit 2; }
sub="${1:-}"
case "$sub" in
  diff|log|show|grep|range-diff|rev-parse|merge-base) shift ;;
  *) refuse "subcommand '${sub:-<none>}' (allowed: diff log show grep range-diff rev-parse merge-base)" ;;
esac

full=0; [ "$sub" = grep ] && [ "${1:-}" = --full ] && { full=1; shift; }
banned="output open-files-in-pager ext-diff textconv exec upload-pack config-env"
# Paths outside the repository: git diff runs as --no-index on its own when one is given
# (`diff /dev/null /etc/hosts`), so refuse them by shape, whether before or after `--`.
# The same for a value attached to an option (`--name=/x`), and grep's pattern file (`-f<file>`,
# `--file=<file>`), which would read patterns from any file.
outside() { case "$1" in /*|~*|..|../*|*/..|*/../*) return 0 ;; esac; return 1; }
# A grep pattern is text, not a path ("/api/v1"): the value after -e, or without any -e the first plain argument.
ispat=0; next=0; [ "$sub" = grep ] && { ispat=1; for a in "$@"; do case "$a" in --) break ;; -[!-]*e*|--regexp*) ispat=0 ;; esac; done; }
for a in "$@"; do
  if [ "$next" = 1 ]; then next=0; continue; fi
  if [ "$sub" = grep ]; then case "$a" in --) ispat=0 ;; -e) next=1 ;; -*) ;; *) [ "$ispat" = 1 ] && { ispat=0; continue; } ;; esac; fi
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
  grep)
    [ "$full" = 0 ] || g --no-textconv "$@"
    # shellcheck source=scripts/_excludes.sh
    . "$(cd "$(dirname "$0")" && pwd)/_excludes.sh"
    # Split the arguments at the point where paths start, to add the excludes as pathspecs. Without
    # "--", that is the first argument after the pattern that is not a revision.
    pre=(); paths=(); pat=0; skip=0; inpaths=0
    for a in "$@"; do
      if [ "$inpaths" = 1 ]; then paths+=("$a"); continue; fi
      if [ "$skip" = 1 ]; then skip=0; pre+=("$a"); continue; fi
      case "$a" in
        --) inpaths=1; continue ;;
        -e) pat=1; skip=1 ;;
        -e*|--regexp=*) pat=1 ;;
        -A|-B|-C|-m|--max-depth|--threads|--after-context|--before-context|--context|--max-count) skip=1 ;;
        -*|'('|')'|'!') ;;
        *) if [ "$pat" = 0 ]; then pat=1
           elif ! git rev-parse -q --verify "$a^{object}" >/dev/null 2>&1; then inpaths=1; paths+=("$a"); continue; fi ;;
      esac
      pre+=("$a")
    done
    ex=()
    if [ "${#paths[@]}" -gt 0 ] && printf '%s/\n' "${paths[@]}" | grep -Eq "$VENDOR"; then :   # asked for one of them by name
    else
      while IFS= read -r n; do [ -n "$n" ] || continue
        ex+=(":(top,exclude,glob)**/$n/**"); done <<< "$EXCLUDE_NAMES"
    fi
    out="$(mktemp)" || exit 2; trap 'rm -f "$out"' EXIT
    run() { git -c core.pager=cat -c core.fsmonitor=false --no-pager grep --no-textconv "$@"; }
    # an exclude on its own means "everything but", so ":/" is only needed beside real paths
    run ${pre[@]+"${pre[@]}"} -- ${paths[@]+"${paths[@]}"} ${ex[@]+"${ex[@]}"} > "$out"; rc=$?
    n="$(wc -l < "$out" | tr -d ' ')"
    if [ "$n" -gt 200 ]; then
      echo "git-safe: $n lines; per file (top 20), then the first 60. Narrow the pattern or path, or use \"grep --full\"."
      run -c ${pre[@]+"${pre[@]}"} -- ${paths[@]+"${paths[@]}"} ${ex[@]+"${ex[@]}"} 2>/dev/null | awk -F: '{ print $NF "\t" $0 }' | sort -rn | head -n 20 | cut -f2- | sed 's/^/  /'
      echo; head -n 60 "$out" | cut -c1-300
    else cut -c1-600 "$out"; fi
    if [ "${#ex[@]}" -gt 0 ]; then
      files() { run -l ${pre[@]+"${pre[@]}"} -- "$@" 2>/dev/null | wc -l; }
      m=$(( $(files ${paths[@]+"${paths[@]}"}) - $(files ${paths[@]+"${paths[@]}"} "${ex[@]}") ))
      [ "$m" -eq 0 ] || echo "git-safe: $m more file(s) match in excluded folders (context/search-excludes.txt)" >&2
    fi
    exit "$rc" ;;
  *) g "$@" ;;
esac
