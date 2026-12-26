---
id: BUG-API-DELETE-OLDER-OLD-FORMAT
title: "DELETE /api/report?seconds= ignores the zone of old-format rows"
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
`JpaReportService.deleteAllOlderThanDate` compares the raw `createdDateTime` column with a UTC date. Rows with `version` 0 hold the time of the server zone, so west of UTC they are deleted some hours too early. The scheduled cleanup filters them again by `ReportEntity.getCreatedDateTime()`, this endpoint does not.

## Acceptance
- [ ] S1 A `version` 0 report younger than the given date stays when the server zone is west of UTC
