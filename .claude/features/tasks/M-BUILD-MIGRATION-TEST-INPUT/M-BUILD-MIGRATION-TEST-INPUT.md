---
id: M-BUILD-MIGRATION-TEST-INPUT
title: Gradle does not rerun MigrationScriptTest when only migration.sql changes
status: todo
priority: P3
owner:
epic:
spec: none
created: 2026-12-26
closed:
note:
---

## Context
`migration.sql` is no declared input of the `test` task, so a local change of that file alone can leave `test` up to date. A fresh checkout, as in CI, runs it always.

## Acceptance
- [ ] S1 After a change of `migration.sql` only, `./gradlew test` runs again
