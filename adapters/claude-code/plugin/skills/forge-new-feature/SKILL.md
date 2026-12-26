---
name: forge-new-feature
description: "Use when the task is adding new functionality that doesn't exist yet in the codebase."
---

This is a thin wrapper. The workflow lives in one place, the toolkit files below, so there is a
single copy to maintain.

1. Read `$FORGE_HOME/AGENTS.md` (four rules, path choice) if it is not loaded. A lite-path task
   stops here (the four rules cover it, skill file included); on the full path read `$FORGE_HOME/memory/workflow.md` and follow it.
2. Only when the developer asked for a written spec: follow `$FORGE_HOME/memory/workflow-spec.md`
   and `$FORGE_HOME/skills/new-feature.md` instead.

If `FORGE_HOME` is not set, ask the developer where the Forge-guide toolkit is kept
(`export FORGE_HOME=<path>`). Do not guess a path.
