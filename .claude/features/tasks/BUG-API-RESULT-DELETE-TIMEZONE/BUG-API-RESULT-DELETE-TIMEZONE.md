---
id: BUG-API-RESULT-DELETE-TIMEZONE
title: "DELETE /api/result/{uuid} returns created in the server zone"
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
`ResultService.internalDeleteByUUID` builds `created` with `ZoneId.systemDefault()`, while `GET /api/result` uses UTC. `docs/COMPATIBILITY.md` promises UTC for `ResultResponse.created`.
Open: it changes a REST answer, so the maintainer decides about the release note.

## Acceptance
- [ ] S1 `GET` and `DELETE` return the same `created` for the same result when the server zone is not UTC
