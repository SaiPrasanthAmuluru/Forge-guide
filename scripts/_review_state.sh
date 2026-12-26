# shellcheck shell=bash disable=SC2154
# _review_state.sh - sourced after _state.sh. Where a review's own record lives: what the triage
# listed, which diffs were printed, what was read, open doubts and the playbook entries loaded.
# <root>/<head>/stamp-<base>, <root>/<head>/doubts.md, <root>/<head>/playbook, <root>/files-read, and
# <root>/current naming the review in progress. FORGE_REVIEW_DIR moves <root>, for runners whose
# checkout is thrown away before the verdict is checked. <head> is the commit, or local-<commit>
# for uncommitted work.
review_root() { printf '%s\n' "${FORGE_REVIEW_DIR:-$state/logs/.review}"; }
# a revision as a folder name: the full commit when this repository knows it, else the text itself
review_key() {
  rk_="$(git rev-parse -q --verify "$1^{commit}" 2>/dev/null)" || rk_="$1"
  printf '%s' "$rk_" | tr -c 'A-Za-z0-9._-' '_'
}
# does revision text $1 mean the stored key $2? (same commit, or an abbreviated hash of it)
review_same() {
  [ "$(review_key "$1")" = "$2" ] && return 0
  case "$1" in *[!0-9a-f]*|?|??|???|????|?????|??????) return 1 ;; esac
  case "$2" in "$1"*) return 0 ;; esac; return 1
}
# review_dir <head text>: the folder of that review, nothing when there is none
review_dir() {
  rr_="$(review_root)"
  for rd_ in "$rr_"/*/; do
    [ -d "$rd_" ] || continue; rd_="${rd_%/}"
    if review_same "$1" "${rd_##*/}"; then printf '%s\n' "$rd_"; return 0; fi
  done
  return 1
}
review_current() {
  rc_="$(cat "$(review_root)/current" 2>/dev/null)"; [ -n "$rc_" ] && [ -d "$(review_root)/$rc_" ] || return 1
  printf '%s\n' "$(review_root)/$rc_"
}
# review_begin <head key>: make it the review in progress, so doubt.sh and playbook.sh know where to write
review_begin() {
  if [ -z "${FORGE_REVIEW_DIR:-}" ]; then state_dirs || return 1; fi
  mkdir -p "$(review_root)/$1" && printf '%s\n' "$1" > "$(review_root)/current"
}
# high_files <diff-scope output>: the HIGH paths of its READ list
high_files() {
  awk '/^-- READ/ { r = 1; next } /^-- / || /^READ total/ { r = 0 } r && /^HIGH / && /tok  / { l = $0; sub(/.*tok  /, "", l); sub(/  \[removal only.*$/, "", l); print l }' "$1"
}
# review_watch <head text>: the branch whose next commit makes a review of that head old, as a stamp row
review_watch() {
  [ "$1" = HEAD ] ||
  for rw_ in "refs/heads/$1" "refs/remotes/$1" "refs/remotes/${FORGE_REMOTE:-origin}/$1"; do
    git rev-parse -q --verify "$rw_" >/dev/null 2>&1 && { printf 'watch\t%s\n' "$rw_"; return 0; }; done
  [ "$(git rev-parse -q --verify "$1^{commit}" 2>/dev/null)" = "$(git rev-parse HEAD 2>/dev/null)" ] || return 0
  rw_="$(git symbolic-ref -q HEAD)" && printf 'watch\t%s\n' "$rw_"; return 0
}
# review_blobs <file: changed paths>: the content of each uncommitted file, as stamp rows
review_blobs() {
  while IFS= read -r rb_; do case "$rb_" in ''|.forge/*) continue ;; esac
    printf 'blob\t%s\t%s\n' "$(git hash-object -- "$rb_" 2>/dev/null || echo gone)" "$rb_"; done < "$1"
}
# write_stamp <head key> <base key> <file: HIGH paths> <file: changed paths> <file: paths whose whole diff was printed> [file: more rows]
# A second prep of the same range keeps the first start time, so reads made in between still count.
write_stamp() {
  review_begin "$1" || return 1; ws_="$(review_root)/$1"
  st_="$(awk -F'\t' '$1 == "time" { print $2; exit }' "$ws_/stamp-$2" 2>/dev/null)"; [ -n "$st_" ] || st_="$(date +%s)"
  { printf 'time\t%s\nhead\t%s\nbase\t%s\nhigh_count\t%s\n' "$st_" "$1" "$2" "$(grep -c . "$3" || true)"
    sed '/^$/d; s/^/high	/' "$3"; sed '/^$/d; s/^/file	/' "$4"; sed '/^$/d; s/^/shown	/' "$5"; [ -z "${6:-}" ] || cat "$6"; } > "$ws_/stamp-$2.tmp" && mv "$ws_/stamp-$2.tmp" "$ws_/stamp-$2"
  # keep the 20 newest reviews
  # shellcheck disable=SC2012
  ( cd "$(review_root)" && ls -dt -- */ 2>/dev/null | tail -n +21 | while IFS= read -r old_; do rm -rf "./${old_%/}"; done )
}
