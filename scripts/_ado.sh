# shellcheck shell=bash disable=SC2034
# _ado.sh - sourced by every script that talks to Azure DevOps, so they accept the same token and
# build the same URLs. Needs curl and python3.
# Token, first found wins: $FORGE_AZURE_PAT; the macOS Keychain item "forge-azure-pat"; in a pipeline
# $SYSTEM_ACCESSTOKEN. The API root is https://dev.azure.com/<org>, or $FORGE_AZURE_API (tests, or a
# server of your own).
ado_token() {   # sets ado_tok and ado_scheme (basic or bearer); 1 when there is none
  ado_tok="${FORGE_AZURE_PAT:-}"; ado_scheme=basic
  [ -n "$ado_tok" ] || ado_tok="$(security find-generic-password -s forge-azure-pat -w 2>/dev/null || true)"
  [ -n "$ado_tok" ] || { ado_tok="${SYSTEM_ACCESSTOKEN:-}"; ado_scheme=bearer; }
  [ -n "$ado_tok" ]
}
ado_no_token="no token: set FORGE_AZURE_PAT, save the Keychain item forge-azure-pat (see scripts/pr-threads.sh), or run in a pipeline with SYSTEM_ACCESSTOKEN"
# one path segment, encoded once: names from the origin URL may already be encoded
ado_enc() { python3 -I -c 'import sys,urllib.parse;print(urllib.parse.quote(urllib.parse.unquote(sys.argv[1]),safe=""))' "$1"; }
# ado_urls <org/project/repo>: sets ado_root (organisation), ado_project and ado_repo (API paths)
ado_urls() {
  au_="${1#*/}"
  ado_root="${FORGE_AZURE_API:-https://dev.azure.com/$(ado_enc "${1%%/*}")}"; ado_root="${ado_root%/}"
  ado_project="$ado_root/$(ado_enc "${au_%%/*}")"
  ado_repo="$ado_project/_apis/git/repositories/$(ado_enc "${au_#*/}")"
}
# ado_curl <curl arguments>: the token goes through stdin, never on the command line
ado_curl() {
  if [ "$ado_scheme" = bearer ]; then printf 'header = "Authorization: Bearer %s"\n' "$ado_tok"; else printf 'user = ":%s"\n' "$ado_tok"; fi \
    | curl -sS -K - -H 'Accept: application/json' "$@"
}
