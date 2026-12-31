---
last_updated: "2026-12-26"
update_every: 10d
---

# Allure Server

- Follow [CONTRIBUTING.md](CONTRIBUTING.md) for branch, PR, build, and test rules. Base changes on `master`.
- Read `.claude/convention/reference-patterns.md` before changing web code, `.claude/convention/testing-conventions.md` before adding or changing tests, and `.claude/convention/project-architecture.md` before adding a file, setting or migration.
- Use the Gradle wrapper: `./gradlew build` (Java 25 toolchain). Do not skip tests or add a Node toolchain.
- Do not edit or commit generated YouTrack code or the generated Tailwind stylesheet. Change the source and regenerate as described in the contribution guide.
- Setup maintenance covers agent guidance and the contribution guide. Keep product code, release workflows, branch rules, and CI unchanged.

After every finished large task run `/memory-sync` (Claude Code only).

Before you create or edit an agent, skill, rule, another instruction file or a file with `update_every`, read `.claude/freshness.md` once per session and follow it.
