---
id: M-BUILD-PIN-JAVA-VERSION
title: Workflows take a floating Java 25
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
`check.yml`, `release.yml` and `codeql.yml` ask `setup-java` for `25`, while both stages of the `Dockerfile` name an exact version. The released jar and the image can be built by different JDKs.
Open: whether an exact version is wanted here, Dependabot does not raise it.

## Acceptance
- [ ] S1 The three workflows and the `Dockerfile` name the same JDK version, or a document says why not
