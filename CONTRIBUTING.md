# Contributing

Thanks for considering it. This document covers building, testing, commit and branch naming, and
what a pull request needs to be merged.

## Prerequisites

Install Git and a JDK compatible with the Gradle wrapper. CI uses JDK 25. `build.gradle` declares a
Java 25 compilation toolchain. If the host has no matching JDK, Gradle downloads one on the first
build through the `org.gradle.toolchains.foojay-resolver-convention` plugin in `settings.gradle`.

Always use the Gradle wrapper, `./gradlew`. Do not use a locally installed `gradle`.

The application and its build use no Node, npm or `package.json`. Never add a JS toolchain to either.
The JTE Gradle plugin precompiles UI templates. `tailwindDownload` automatically fetches the
standalone Tailwind binary into `build/tailwind/` to build CSS.

## Build

```bash
./gradlew build
```

The build generates YouTrack code from OpenAPI, precompiles JTE templates, builds Tailwind CSS,
compiles and tests the application, runs `bootJar`, and writes the CycloneDX SBOM to
`build/reports/bom.json` and `build/reports/bom.xml`.

Useful subsets:

```bash
./gradlew bootRun          # run locally on http://localhost:8080
./gradlew bootJar          # runnable jar -> build/libs/allure-server-*.jar
./gradlew openApiGenerate  # regenerate YouTrack API interfaces and DTOs
./gradlew tailwindBuild    # rebuild static/css/app.css only
```

`openApiGenerate` writes YouTrack code to `build/generated/`. `tailwindBuild` writes
`src/main/resources/static/css/app.css`. Both outputs are gitignored. Never hand-edit or commit them.

- For YouTrack changes, fix `src/test/resources/tms/openapi-youtrack.json` or the post-processing
  in `build.gradle`, then regenerate.
- For stylesheet changes, edit `src/main/frontend/input.css`, `tailwind.config.js` or the relevant
  templates under `src/main/jte`, then rebuild with `tailwindBuild`.

## Test

```bash
./gradlew test
```

To merge into `master`, a pull request must retain at least 38 test classes and at least 255 tests,
with 0 failures and 0 skips.

One class:

```bash
./gradlew test --tests ru.iopump.qa.allure.helper.UtilTest
```

One method:

```bash
./gradlew test --tests "*.UtilTest.methodName"
```

Use JUnit 5 and AssertJ. Prefer the lowest test level that proves the behavior. For cases that
vary only in data, prefer one table-driven parameterized test.

Test style is not negotiable:

- GIVEN, WHEN and THEN comments marking the three parts of every test.
- `@DisplayName` phrased as "should {behavior} when {condition}".
- Concrete assertions. `isEqualTo(v)`, `hasSize(n)`, `containsExactly(...)`. A test whose final
  assertion is `isNotNull()` or `isNotEmpty()` asserts nothing useful and will be rejected.
- A description on every assertion: `assertThat(x).as("report id").isEqualTo(expected)`.
- No `if` inside a test. Assert the precondition, then assert unconditionally.
- No logging in tests. Assert the value or the side effect.
- For additive changes to `migration.sql`, follow `MigrationScriptTest`. Run the script twice and
  verify that the change applies once and existing rows survive.
- For cache behavior in controller slice tests, enable a working cache, for example with
  `@AutoConfigureCache(cacheProvider = CacheType.SIMPLE)`. The default cache is a no-op.

Never disable a test to make the build pass. Never use `-x test` outside the existing Docker image
build, which runs `bootJar -x test` because `check.yml` runs the tests separately.

## Commits

Conventional commits, one line, imperative:

```
type(scope): summary
```

Allowed types: `feat`, `fix`, `hotfix`, `docs`, `refactor`, `ci`. Scope is the area touched, for
example `api`, `web`, `build`, `security`. A body is only needed when the reason is not obvious
from the diff.

```
feat(api): add since filter to report listing
fix(web): keep sort order after htmx swap
ci(release): attach the SBOM to the GitHub release
```

Do not add AI attribution or co-author trailers.

## Branches

Same type prefix, then a kebab-case summary:

```
feat/slack-thread-bridge
fix/report-cleanup-race
docs/contributing-guide
```

Branch from `master`. One task, one branch, one pull request. Do not split part of an open task
onto a second branch.

## Pull Requests

Open an issue first for anything beyond a typo fix or a small bug. It costs less to be told an
approach is wrong before the code exists.

A pull request that gets merged quickly looks like this:

- One focused change. Unrelated cleanup belongs in its own PR.
- `./gradlew build` passes locally before pushing.
- Tests covering the new behavior, written to the rules above.
- No formatting churn in files the change does not touch.
- A description saying what changed and why, and how it was verified.
- Pin GitHub Actions to `@vX.Y.Z` and the Dockerfile syntax directive to `X.Y.Z`.
- Pin exact versions for new dependencies, plugins, Docker tags and frontend assets. Never use
  `latest` or ranges. In `gradle/dependencies.gradle`, omit explicit versions for Spring Cloud
  starters. The pinned Spring Cloud BOM supplies them.
- Update documentation when user-visible behavior changes. Keep shared settings in `README.md`
  and `docs/DOCKERHUB.md` consistent, including defaults and fallback behavior. Add new settings
  to both documents and both Compose files. CI rejects Docker Hub descriptions over 25,000 characters.

CI runs `./gradlew --stacktrace --info build` on pull requests, pushes to `master`, and all tags.
A red build will not be reviewed.

## What Will Not Be Accepted

- A change without tests, when the change is testable.
- A reformat, rename or restructure with no behavior change and no prior discussion.
- Anything introducing Node, npm, pnpm or a JS bundler into the application or its build.
- Hand-edited files under `build/generated/`, or a committed `static/css/app.css`.
- A breaking change to the public REST API (`/api/result`, `/api/report`, the DTOs, config property
  names) without a deprecation path and a release note.
- A change to the Docker launcher. `-Dloader.path=/ext` with the Spring Boot `PropertiesLauncher`
  is what makes external plugin JARs load, and changing it breaks every deployment using them.
- A new dependency where a few lines of code would do.

## Code of Conduct

Participation is covered by [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## License

Contributions are licensed under Apache-2.0, the same as the project. Opening a pull request means
you agree to that.
