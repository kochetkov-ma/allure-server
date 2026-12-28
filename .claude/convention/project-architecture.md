---
doc_type: llm
version: "8.6.0"
content_version: "8.6.0"
generated_by: "brewcode:convention-setup"
last_updated: "2026-12-26"
code_read: "2026-12-26"
update_every: 7d
---
# Project architecture

## Where things live

| Surface | Path | Note |
|---|---|---|
| REST API | `src/main/java/ru/iopump/qa/allure/controller/` | the error advice covers this package only; bodies are in `src/main/java/ru/iopump/qa/allure/model/` |
| Web pages | `src/main/java/ru/iopump/qa/allure/web/` | templates in `src/main/jte/`; views get records, never `UserEntity` (it carries the password hash) |
| Access rules | `src/main/java/ru/iopump/qa/allure/security/SecurityConfiguration.java` | first match wins; the legacy branch with `basic.auth.enable` has its own list |
| JSON of the whole API | `src/main/java/ru/iopump/qa/allure/api/FeignConfiguration.java::jsonCustomizer` | drops null fields from every REST answer, not only from Feign calls |
| Files of reports | `src/main/java/ru/iopump/qa/allure/config/RedirectConfiguration.java::addResourceHandlers` | the security matcher is built from the same `reports().dir()`: change both or reports become public |
| Link to the latest report | `src/main/java/ru/iopump/qa/allure/helper/ServeRedirectHelper.java::mapRequestTo` | map in memory, refilled from active reports at startup |
| Scheduled cleanup | `src/main/java/ru/iopump/qa/allure/service/CleanUpServiceConfiguration.java` | works on the repository and the disk directly, bypasses `JpaReportService` |
| Runtime switch for API access | `src/main/java/ru/iopump/qa/allure/service/SystemSettingsService.java` | the database wins; the yaml value counts on the first start only |

## Build, generated code, migrations

| What | Path | Trap |
|---|---|---|
| Schema change | `migration.sql` | nothing runs it: Hibernate `ddl-auto: update` alters the tables, the file is for operators; add the statement under the new version |
| New build input outside `src/` | `Dockerfile` | the image copies only `gradle/`, the wrapper, the build files, `src/` and the Tailwind config; a local build stays green |
| Plugin discovery | `gradle/dependencies.gradle` | `classgraph` looks unused, without it no `AllureServerPlugin` is found and only a log line says so |
| Bump of the OpenAPI generator | `build.gradle` | regex fixes on `BaseBundleDto` stop the build when the generated shape changes |
| Bump of htmx or Alpine | `src/main/resources/static/js/htmx.min.js` | vendored by hand; the version in `build.gradle` is a note, it downloads nothing |
| Tailwind classes | `tailwind.config.js` | scans templates only: a class name built in Java is missing from the CSS |
| Bundled Allure plugins | `src/main/resources/plugins/` | copied to the working folder at startup, unless `allure.plugins.directory` names another one |
| Style files | `config/checkstyle/checkstyle.xml` | Gradle and CI run neither this nor PMD nor SpotBugs: a green build says nothing about style |
| File names | `.gitignore` | names with "generated" or "-private" are ignored, such a source file never reaches the commit |

## Naming (only where it differs from the language norm)

| Kind | Example | Rule |
|---|---|---|
| Web records | `src/main/java/ru/iopump/qa/allure/web/dto/UserRow.java` | `*Form` = input, `*Row` = table line, `*View` = page data; rows and views are mostly built by a static `from` |
| Tables | `src/main/java/ru/iopump/qa/allure/entity/ApiTokenEntity.java` | explicit `app_` prefix (3 of 4); `report_entity` is the old default name |

## Deliberate deviations

| Path | Why it stays |
|---|---|
| `src/main/java/ru/iopump/qa/allure/Application.java` | excludes Boot security and the error page: an error that no advice handles gives the bare container page |
| `src/main/java/ru/iopump/qa/allure/service/TokenPolicy.java` | token limits are policy, kept out of the `UserRole` enum |
| `src/main/java/ru/iopump/qa/allure/security/ApiTempPasswordGuardFilter.java` | blocks a temporary password on the API only: report content and API tokens are exempt by design |
| `docs/DOCKERHUB.md` | a second README, because Docker Hub cuts at 25000 characters and CI fails above; a new setting goes into both and into both compose files |
