---
doc_type: llm
version: "8.4.2"
content_version: "8.1.0"
generated_by: "brewcode:convention-setup"
last_updated: "2026-12-26"
---
# Reference patterns

## Security and users

| Work | Copy from | Keep / trap |
|---|---|---|
| New POST or DELETE under /app | `src/main/java/ru/iopump/qa/allure/security/SecurityConfiguration.java::securityFilterChain` | add a matcher with `mutationAuthorizationManager`: a path without one falls to `permitAll`, and CSRF alone lets anonymous visitors write |
| New admin page | `src/main/java/ru/iopump/qa/allure/web/AdminUsersController.java::AdminUsersController` | class-level `@PreAuthorize` is the only gate: the filter chain has no matcher for /app/admin |
| New servlet filter in the security chain | `src/main/java/ru/iopump/qa/allure/security/SecurityConfiguration.java::apiTokenFilterRegistration` | a `@Component` filter also needs a disabled `FilterRegistrationBean`, else it runs twice; simpler: no `@Component`, `new` it in the chain (2 of 3 do) |
| Path check in a filter | `src/main/java/ru/iopump/qa/allure/security/ForcePasswordChangeFilter.java::relativePath` | `getRequestURI()` contains the context path, a prefix check on it silently turns the filter off |
| Who is the current user | `src/main/java/ru/iopump/qa/allure/security/CurrentUserProvider.java::current` | never null: anonymous = guest, whose id may be null; check id and role before a write |
| Principal for a new login method | `src/main/java/ru/iopump/qa/allure/security/ApiTokenAuthenticationFilter.java::doFilterInternal` | put a `UserDetails` with the username into the context, never `UserEntity`: consumers look the row up by name |
| Guard on user actions | `src/main/java/ru/iopump/qa/allure/service/UserManagementService.java::delete` | rules live in the service; extend `SelfProtectionException` and the admin page shows it as a flash message |
| Write on every authenticated request | `src/main/java/ru/iopump/qa/allure/service/AuthStampService.java::touchTokenLastUsed` | own `REQUIRES_NEW` transaction plus a bulk update without `@Version`: an entity save turns a valid login into a 500 |

## Data

| Work | Copy from | Keep / trap |
|---|---|---|
| New entity | `src/main/java/ru/iopump/qa/allure/entity/UserEntity.java::UserEntity` | equality on id only, no `@Data`, `Instant` for time (3 of 4 entities) |
| New NOT NULL column | `src/main/java/ru/iopump/qa/allure/entity/UserEntity.java::passwordTemporary` | needs `columnDefinition` with a default: Hibernate alters live tables that have rows, on H2 and on Postgres |
| Save a new row | `src/main/java/ru/iopump/qa/allure/service/UserManagementService.java::createUser` | go on with the returned instance: id is preset and `@Version` primitive, so `save` merges and leaves the argument detached |
| New table that references a user | `src/main/java/ru/iopump/qa/allure/service/UserManagementService.java::delete` | delete its rows there first: foreign keys have no cascade |
| Limit per user (count, then insert) | `src/main/java/ru/iopump/qa/allure/service/ApiTokenService.java::createToken` | take `findByIdForUpdate` on the owner before the count, else two requests pass the limit |
| Seed a row at startup | `src/main/java/ru/iopump/qa/allure/service/SystemSettingsService.java::run` | `ApplicationRunner`, not `@PostConstruct`; catch `DataIntegrityViolationException`, replicas share one database |
| In-memory copy of a DB value | `src/main/java/ru/iopump/qa/allure/service/SystemSettingsService.java::updateRequireApiAuth` | publish in `afterCommit`: after a rollback the API could stay open on a value that was never stored |

## Reports, results, plugins

| Work | Copy from | Keep / trap |
|---|---|---|
| Unpack an upload | `src/main/java/ru/iopump/qa/allure/service/ResultService.java::unzipAndStore` | single owner of the zip-slip and zip-bomb checks; the overload takes another target folder |
| UUID from a request | `src/main/java/ru/iopump/qa/allure/service/PathUtil.java::UUID_PATTERN` | validate at the boundary: `ResultService` resolves the string to a folder and deletes it unchecked |
| Another way to create a report | `src/main/java/ru/iopump/qa/allure/service/JpaReportService.java::uploadReport` | also map the redirect, trim history, switch the previous one off; plugins run only in `generate`, so branding is an explicit call |
| Report links | `src/main/java/ru/iopump/qa/allure/web/ReportsWebController.java::loadRows` | `generateUrl` takes `reports().dir()`, `generateLatestUrl` takes `reports().path()`; swapped arguments compile and give dead links |
| Change of results or reports | `src/main/java/ru/iopump/qa/allure/web/ResultsWebController.java::generate` | `@CacheEvict` on the handler (15 of them); GET /api/result is cached without expiry |
| New report plugin | `src/main/java/ru/iopump/qa/allure/helper/plugin/BrandingPlugin.java::BrandingPlugin` | created by classpath scan, not by Spring: no-arg constructor, beans only through `Context.beanFactory()` |

## Web, REST, settings

| Work | Copy from | Keep / trap |
|---|---|---|
| Error in a page handler | `src/main/java/ru/iopump/qa/allure/web/WebExceptionAdvice.java::handleUserNotFound` | typed exception -> flash and redirect; a plain `IllegalArgumentException` stays a 500 on purpose, while the REST advice answers 400 with its message |
| New page section | `src/main/java/ru/iopump/qa/allure/web/WebExceptionAdvice.java::redirectTargetFor` | add its prefix, else its errors land on the reports page; the advice class lists need no entry, they cover the whole package |
| New template with a form | `src/main/jte/admin/users/index.jte` | every POST form includes `partials/csrf.jte` (18 of 18); declare and pass on the layout parameters; delete = hidden `_method` |
| Delete through htmx | `src/main/java/ru/iopump/qa/allure/web/ResultsWebController.java::delete` | keep `@ResponseStatus(SEE_OTHER)`: after a 302 the browser repeats DELETE on the list page |
| User text in an Alpine attribute | `src/main/jte/partials/copy_button.jte` | pass it through `data-*` and `$el.dataset`: JTE does not escape for JavaScript in `@click` or `x-data` |
| New colour | `src/main/frontend/input.css` | RGB triple in both theme blocks plus a name in `tailwind.config.js`; `dark:` variants do not follow the theme switch |
| New settings class | `src/main/java/ru/iopump/qa/allure/properties/AppSecurityProperties.java::AppSecurityProperties` | register it in `src/main/java/ru/iopump/qa/allure/Application.java::Application`; boxed constructor types, else a default for a missing key never applies |

## Do not copy

| Seen in | Why | Instead |
|---|---|---|
| `src/main/java/ru/iopump/qa/allure/entity/ReportEntity.java::ReportEntity` | `@Data` on an entity; `version` is the data format (1 = UTC), not a lock; `size` is KB while the page rows use bytes | `src/main/java/ru/iopump/qa/allure/entity/UserEntity.java::UserEntity` |
| `src/main/java/ru/iopump/qa/allure/controller/AllureReportController.java::getAllCached` | called through `this`, so `@Cacheable` never applies | `src/main/java/ru/iopump/qa/allure/service/SystemSettingsService.java::self` |
| `src/main/java/ru/iopump/qa/allure/properties/TmsProperties.java::TmsProperties` | `@Data` prints the token in `toString` | `src/main/java/ru/iopump/qa/allure/properties/BasicProperties.java::BasicProperties` excludes the secret |
| `src/main/java/ru/iopump/qa/allure/helper/plugin/youtrack/MarkdownStatisticModel.java::Row` | field `passed` holds the Failed column and `failed` the Passed one | go by the table head and `src/main/java/ru/iopump/qa/allure/helper/plugin/YouTrackPlugin.java::launchResultsToMarkdownStatisticModel` |
| `src/main/java/ru/iopump/qa/allure/web/ReportsWebController.java::requireNonEmptyZip` | one of 4 private copies, this one lacks the content-type check | `src/main/java/ru/iopump/qa/allure/web/ResultsWebController.java::requireNonEmptyZip` |
