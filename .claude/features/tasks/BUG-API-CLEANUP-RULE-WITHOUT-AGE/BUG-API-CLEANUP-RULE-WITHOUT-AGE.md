---
id: BUG-API-CLEANUP-RULE-WITHOUT-AGE
title: A cleanup path rule without ageDays deletes every report of that path
status: todo
priority: P2
owner:
epic:
spec: none
created: 2026-12-26
closed:
note:
---

## Context
`CleanUpProperties.PathCleanUpItem.ageDays` is a primitive: a rule in `allure.clean.paths` that names only `path` binds to 0, and the next run deletes all reports of that path. For the same reason the fallback of 90 days for `ageDays` in the constructor never applies; only `application.yaml` supplies it.

## Acceptance
- [ ] S1 A path rule without `ageDays` does not delete a report younger than the global age, or the start fails with a message that names the rule
- [ ] S2 A missing global `ageDays` gives the documented 90
