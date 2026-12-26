---
claude_line: "AGENTS.md"
doc_type: llm
generated_by: "brewdoc:memory-sync-setup"
last_updated: "2026-12-26"
files_cksum: "writer.md:2068134966 checker.md:3712371119 docs-guide.md:2333789094 memory-guide.md:140935594 agent-audit.md:2171476681 prompting-guide.md:1497128404 hard-sync.md:1296415813 verify.sh:2827807113 SKILL.md:2379782963"
---
# What /memory-sync knows about this project

Documentation: context only
Language: English; other languages only as trigger words in descriptions
Emphasis: none

## Files

The first row that matches a file counts; a file without a row is edited by `general-purpose`.

| Files | Treatment | Owner | Why |
|---|---|---|---|
| `CONTRIBUTING.md` | edit | allure-build | `AGENTS.md` tells every session to follow it |
| `docs/COMPATIBILITY.md` | check | - | the published REST and configuration contract, the owner decides about it |

## Facts

| Claim | How to verify |
|---|---|
| Java version of the build | `rg -n 'languageVersion' build.gradle` |
| Command that CI runs | `rg -n 'gradlew' .github/workflows/check.yml` |
| Smallest number of test classes and tests | `rg -n 'at least [0-9]+ test' CONTRIBUTING.md` |
| Number of test classes | `git ls-files 'src/test/java/*Test.java'` |
| Tag pattern that releases | `rg -n -A3 '^  push:' .github/workflows/release.yml` |
| Pushes that publish a branch image | `rg -n -A5 '^on:' .github/workflows/branch-image.yml` |
| Size limit of `docs/DOCKERHUB.md` | `rg -n '25000' .github/workflows/dockerhub-description.yml` |
| Plugin loading from `/ext` | `rg -n 'loader.path' Dockerfile` |
| User and group id of the container | `rg -n 'adduser' Dockerfile` |
| Hibernate changes the schema, no migration tool | `rg -n 'ddl-auto' src/main/resources/application.yaml` |
| Spec of the generated YouTrack code | `rg -n 'openapi-youtrack' build.gradle` |
| Versions of htmx, Alpine and Tailwind | `rg -n '^ext\.' build.gradle` |
| Page mutations that have a matcher | `rg -n 'requestMatchers\(HttpMethod' src/main/java/ru/iopump/qa/allure/security/SecurityConfiguration.java` |
| Handlers that evict a cache | `rg -n '@CacheEvict' src/main/java` |
| Files that know the theme key | `rg -l 'allure-server-theme' src/main` |
| Release number of the chart | `rg -n '^version' .helm/allure-server/Chart.yaml` |
| PostgreSQL image | `rg -n 'image: postgres' docker-compose.yml README.md docs/DOCKERHUB.md` |
| Line numbers that the README cites | `rg -n '(Dockerfile\|yaml):[0-9]+' README.md` |
| Time limit of agents | `rg -n 'defaultMinutes' .claude/agent-deadline.json` |

## House rules

| What | Rule |
|---|---|
| Public repository | no secret, private data, path of a machine or name of another project of the owner in any file |
| Default branch | `master`; one task, one branch, one pull request (`CONTRIBUTING.md`) |
| `AGENTS.md` | setup maintenance changes agent guidance and the contribution guide only, never product code, workflows, branch rules or CI |
| Convention rows | name code as `path::symbol`; a count such as "37 of 39" is a fact, count again |
| Domain agents | keep the six headings and their order; a path has one owner; do not repeat `team.md` or the conventions |
| Agent names | also stand in `.claude/teams/default/team.md`, `.claude/features/.kit.json` and `.claude/skills/superreview/slots.txt`; rename in all of them or not at all |
| Agents that a skill starts | `intent-guard` <- `/superreview`, `subagent_type="intent-guard"`; `task-tracker` <- `/superreview`, `subagent_type="task-tracker"`; the domain agents <- the group table of `/superreview` |
| After an edit of agents | `claude plugin validate .claude/agents` passes |
