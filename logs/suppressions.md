# Suppressions

Waivers for MEDIUM findings, written by `scripts/waive.sh`. CRITICAL and HIGH are never waived.
A finding is waived only when it carries `waiver: <id>` and the row below matches its file and
title and has not expired (`scripts/verdict-check.sh` checks this).

| Waiver | File | Finding title | Reason | Added | Expires |
|--------|------|---------------|--------|-------|---------|
