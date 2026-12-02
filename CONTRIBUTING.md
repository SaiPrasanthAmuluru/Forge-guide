# Contributing

Keep `scripts/lint-repo.sh` passing on every commit; CI runs it with the tests in
`.github/workflows/checks.yml`. Contributions must not include proprietary code, internal names or
text copied from other projects (see the README's "Licence and names").

## Releasing

Templates and the reusable workflow pin a release tag, so a pin must never name a tag that is not
on the remote. Order matters:

1. Merge the release changes to `main` and let CI pass.
2. Tag that commit and push the tag: `git tag vX.Y.Z && git push origin vX.Y.Z`.
3. Bump every pin to the new tag in a follow-up commit (`git grep -nE 'v[0-9]+\.[0-9]+\.[0-9]+'`
   lists them) and set `"version"` in `adapters/claude-code/plugin/.claude-plugin/plugin.json`.
4. Run `scripts/check-pins.sh`: it checks the pins against the remote's tags, so a tag that exists
   only in your clone does not pass.
