# Cursor adapter

`rules/forge-guide.mdc` is a project rule that points Cursor's agent at the toolkit's
`AGENTS.md`, the same single entry point every other agent uses. Copy it into a project:

```bash
mkdir -p .cursor/rules && cp "$FORGE_HOME/adapters/cursor/rules/forge-guide.mdc" .cursor/rules/
```

Set `FORGE_HOME` in the shell Cursor starts from (or replace `$FORGE_HOME` in the copied file
with the toolkit's path). Reviews run in a fresh chat so they count as the independent pass.
The rule asks the agent not to commit, push, switch branch, stash or reset; it is an instruction, not a block.
Note that `scripts/scrub-agent-config.sh` removes `.cursor/` from a PR checkout before an
automated review, so a PR cannot steer the reviewer through its own rules.
