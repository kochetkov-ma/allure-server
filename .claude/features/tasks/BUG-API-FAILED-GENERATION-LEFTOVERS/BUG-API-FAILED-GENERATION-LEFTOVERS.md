---
id: BUG-API-FAILED-GENERATION-LEFTOVERS
title: A failed report generation leaves traces and loses history
status: closed
priority: P2
owner: kochetkov-ma
epic:
spec: short
created: 2026-12-26
closed: 2026-12-26T22:55:22.391Z
note: "History is copied; link, trimmed folders and results change only after the new report is stored"
---

## Context
`JpaReportService.generate` changes disk and links before the report is stored, so a failure is not undone:
- `copyHistory` moves the history out of the previous report and the `finally` deletes it: the previous report and a retry lose their trends.
- The partly written report folder stays; no row names it, so the scheduled cleanup never removes it.
- The "latest" link is remapped before the save and then points to a report without a row.
- `handleMaxHistory` deletes report folders before the save; if the save fails, their rows come back without files.
- If writing `executor.json` fails, the temporary history stays on disk.

`uploadReport` maps the link and trims the history before the save in the same way.

## Acceptance
- [x] S1 After a failure in the generator, the history trim or the save, the previous report still has its history and is still the latest one
- [x] S2 A failed generation leaves no report folder and no temporary history behind
- [x] S3 Folders trimmed by the history limit are deleted only when the new report is stored
