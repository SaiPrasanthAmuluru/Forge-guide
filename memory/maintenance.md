# Maintaining the toolkit

Read this only when changing the toolkit itself, never for project work.


Rules unverified for a long stretch get re-verified. Every rule costs tokens each time it
loads, so rules and playbook entries that go unused or get overridden repeatedly are
candidates for removal. New recurring bug shapes get a Seen/Action entry in the relevant
`playbooks/<stack>.md` (`playbooks/_template.md`) - only after they actually happen. While
dogfooding, log one entry in `logs/test-runs.md` per real task. Savings or recall claims are
measured with `evals/README.md`, not estimated. Before changing a core file, keep it
agent- and stack-neutral: `scripts/neutrality-check.sh` fails if it names one (tool-specific
wiring belongs in `adapters/`, stack lessons in `playbooks/<stack>.md`).
