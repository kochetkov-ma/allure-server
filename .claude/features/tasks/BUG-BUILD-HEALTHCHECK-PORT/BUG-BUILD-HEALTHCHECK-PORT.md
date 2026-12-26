---
id: BUG-BUILD-HEALTHCHECK-PORT
title: The Docker health check ignores PORT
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
`application.yaml` takes the port from `PORT`, but the `HEALTHCHECK` in the `Dockerfile` always asks port 8080. A container started with another `PORT` works and is reported as unhealthy.

## Acceptance
- [ ] S1 A container started with `-e PORT=9090` becomes healthy, one without `PORT` too
