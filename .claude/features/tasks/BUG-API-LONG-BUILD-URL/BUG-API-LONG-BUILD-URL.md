---
id: BUG-API-LONG-BUILD-URL
title: A build URL over 255 characters makes report creation fail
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
`ReportEntity.buildUrl` is a `varchar(255)`. A longer build URL, or a longer build or executor name that stands in for it, fails in `saveAndFlush` with a database error after the whole report was generated.
Open: refuse such a request with 400 before the generation, or cut the value.

## Acceptance
- [ ] S1 A build URL of 256 characters gives a report, or a 400 that names the field before anything is generated
