# Tasks: <feature name>

Derived from `spec.md`. Each task should be independently verifiable. Size is a rough
relative estimate (S/M/L) - used to sanity-check the ledger, not a formal metric.
One task per line, fields separated by " | " (`scripts/tasks-check.sh <spec dir>` reads them):

- **files:** the files the task changes (comma-separated; a folder ends with `/`).
- **after:** the tasks that must be done first (`-` for none). Tasks with nothing pending can run
  in parallel.
- **done-check:** how to tell it is done: a command for the developer to run (in backticks) or
  `manual: <what to look at>`. The agent does not run builds or tests; it lists them.

- [ ] **T1** [S] <task> | verifies: <criterion #> | files: <path>, <path> | after: - | done-check: `<command>`
- [ ] **T2** [M] <task> | verifies: <criterion #> | files: <path> | after: T1 | done-check: manual: <what to check>
- [ ] **T3** [S] <task> | verifies: <criterion #> | files: <path> | after: T1 | done-check: `<command>`

## Sequencing notes

<Anything about ordering that the after: fields do not say.>
