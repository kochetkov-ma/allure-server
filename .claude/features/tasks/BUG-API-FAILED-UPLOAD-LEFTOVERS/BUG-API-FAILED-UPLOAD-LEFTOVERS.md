---
id: BUG-API-FAILED-UPLOAD-LEFTOVERS
title: A rejected or failed report upload leaves its folder on disk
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
`JpaReportService.uploadReport` unpacks the archive into a new report folder first. If the archive is no Allure report (no `index.html`), or a later step fails, the folder stays; no row names it, so the scheduled cleanup never removes it.

## Acceptance
- [ ] S1 After a rejected archive or a failed save, the reports folder holds no folder of that upload
