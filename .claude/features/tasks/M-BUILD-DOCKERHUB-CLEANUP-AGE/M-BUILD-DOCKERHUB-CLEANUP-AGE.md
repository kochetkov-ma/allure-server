---
id: M-BUILD-DOCKERHUB-CLEANUP-AGE
title: Tell on Docker Hub what a cleanup rule without an age does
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
`README.md` says that a path rule without `ageDays` takes the global age, and that up to 3.0.1 it deleted every report of the path. `docs/DOCKERHUB.md` does not. A merge that changes this file publishes it at once, so it goes in with the next release.

## Acceptance
- [ ] S1 The row `allure.clean.paths[0].age-days` says the same in both files
