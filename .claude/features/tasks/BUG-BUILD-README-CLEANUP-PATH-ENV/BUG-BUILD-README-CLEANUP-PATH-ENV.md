---
id: BUG-BUILD-README-CLEANUP-PATH-ENV
title: ALLURE_CLEAN_PATHS_0_AGE_DAYS alone does not change the shipped rule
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
The settings table of `README.md` lists `manual_uploaded` and `30` as defaults of `allure.clean.paths[0]`. A list from the environment replaces the one from `application.yaml` as a whole: with only the age set, the rule has no path, and `manual_uploaded` reports get the global age. They go later than intended, nothing is lost.

## Acceptance
- [ ] S1 The README says that path and age of a rule are set together
