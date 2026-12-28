---
doc_type: llm
version: "8.6.0"
content_version: "8.6.0"
generated_by: "brewcode:convention-setup"
last_updated: "2026-12-26"
code_read: "2026-12-26"
update_every: 7d
---
# Testing conventions

## Bases and helpers

| Need | Copy from | Trap |
|---|---|---|
| Form of every test | `src/test/java/ru/iopump/qa/allure/service/PasswordChangeServiceTest.java` | package-private class (all but 2); name `subject_outcome`, `_whenCondition` optional; section comments say what: `// GIVEN — a persisted user` (most tests); helpers last, under `///// helpers /////` |
| Page controller | `src/test/java/ru/iopump/qa/allure/web/AdminUsersControllerTest.java` | slice without security: import both advices, both web configurations and `JteAutoConfiguration`, else no view or no flash |
| REST controller | `src/test/java/ru/iopump/qa/allure/controller/AllureResultControllerTest.java` | import `GlobalExceptionHandler`, assert the problem+json body |
| Any `@WebMvcTest` | `src/test/java/ru/iopump/qa/allure/web/SignInControllerTest.java` | always mock `ApiTokenService` and `CurrentUserProvider` (10 of 10), else the context does not start |
| Access rules, CSRF, roles | `src/test/java/ru/iopump/qa/allure/security/AlwaysOnAuthIntegrationTest.java` | slices cannot prove them; a mutation needs `.with(csrf())`, or the 403 comes from CSRF and not from the rule |
| New `@SpringBootTest` | `src/test/java/ru/iopump/qa/allure/security/LastLoginIntegrationTest.java` | own `jdbc:h2:mem` name per class (6 of 6): the default URL opens the local file database |
| Request as the seeded admin | `src/test/java/ru/iopump/qa/allure/security/AlwaysOnAuthIntegrationTest.java::clearTemporaryPassword` | call it first: the default password is temporary, so pages redirect and the API answers 403 |
| Switch `requireApiAuth` in a test | `src/test/java/ru/iopump/qa/allure/security/AllureContentAuthIntegrationTest.java::cleanup` | restore false in `@AfterEach` or `finally`: the context is shared, nothing rolls back |
| Rows in a `@DataJpaTest` | `src/test/java/ru/iopump/qa/allure/service/UserDeletionDataJpaTest.java::persistUser` | `EntityManager.persist`, not `repository.save` (it merges); `clear()` after a bulk query |
| Upload limits, broken archives | `src/test/java/ru/iopump/qa/allure/service/ResultServiceTest.java::zipWithEntry` | small limits through the package-private constructor, archives built in memory |
| Files on disk in a full context | `src/test/java/ru/iopump/qa/allure/security/CustomReportsDirAuthIntegrationTest.java` | point the storage property below `build/`; the default writes into the working copy |
| Service that calls itself through `self` | `src/test/java/ru/iopump/qa/allure/service/SystemSettingsServiceTest.java::setUp` | set `self` by reflection, `afterCommit` needs an active `TransactionSynchronizationManager` |

## Do not copy

| Seen in | Why | Instead |
|---|---|---|
| `src/test/java/ru/iopump/qa/allure/helper/plugin/youtrack/MarkdownStatisticModelTest.java` | prints the result, asserts nothing | `src/test/java/ru/iopump/qa/allure/service/TokenPolicyTest.java` |
| `src/test/java/ru/iopump/qa/allure/helper/plugin/YouTrackPluginTest.java` | dry run without an assertion: green whatever the plugin sends | `src/test/java/ru/iopump/qa/allure/helper/plugin/BrandingPluginTest.java` |
| `src/test/java/ru/iopump/qa/allure/helper/UtilTest.java` | JUnit `assertEquals` with swapped arguments, no description | `src/test/java/ru/iopump/qa/allure/web/HumanSizeTest.java` |
