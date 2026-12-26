package ru.iopump.qa.allure.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.qameta.allure.entity.ExecutorInfo;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import ru.iopump.qa.allure.config.BrandingService;
import ru.iopump.qa.allure.entity.ReportEntity;
import ru.iopump.qa.allure.helper.AllureReportGenerator;
import ru.iopump.qa.allure.helper.ServeRedirectHelper;
import ru.iopump.qa.allure.properties.AllureProperties;
import ru.iopump.qa.allure.repo.JpaReportRepository;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.catchThrowable;

@DataJpaTest
@Transactional(propagation = Propagation.NOT_SUPPORTED)
@Import({JpaReportService.class, ObjectMapper.class})
@EnableConfigurationProperties(AllureProperties.class)
@TestPropertySource(properties = {
    "spring.jpa.hibernate.ddl-auto=create-drop",
    "allure.reports.history-level=1"
})
class JpaReportServiceDataJpaTest {

    @TempDir
    private static Path reportsDir;

    @Autowired
    private JpaReportService service;

    @Autowired
    private JpaReportRepository repository;

    @MockitoBean
    private AllureReportGenerator reportGenerator;

    @MockitoBean
    private ServeRedirectHelper redirection;

    @MockitoBean
    private ResultService resultService;

    @MockitoBean
    private BrandingService branding;

    @DynamicPropertySource
    static void reportsDir(DynamicPropertyRegistry registry) {
        registry.add("allure.reports.dir", () -> reportsDir + "/");
    }

    @ParameterizedTest(name = "build url of {0} characters")
    @CsvSource(nullValues = "null", value = {
        // the column holds 255 characters: a longer value fails in the database, inside saveAndFlush
        "256, DataIntegrityViolationException, true, 'previous active, oldest inactive'",
        "255, null, false, 'new active, previous inactive'"
    })
    @DisplayName("should change older report rows only when the database accepts the new report")
    void generate_changesOlderRowsOnlyWithNewReport(int buildUrlLength, String failure, boolean oldestFolderLeft,
                                                    String expectedRows, @TempDir Path resultDir) throws Exception {
        // GIVEN — an active previous report and one report over the history limit, stored in the database
        final String path = "path-" + buildUrlLength;
        givenReport(path, "previous", 1, true);
        final UUID oldest = givenReport(path, "oldest", 2, false);
        final ExecutorInfo executor = new ExecutorInfo().setBuildUrl("b".repeat(buildUrlLength));

        // WHEN — a new report is generated
        final Throwable thrown = catchThrowable(
            () -> service.generate(path, List.of(resultDir), false, executor, "http://localhost/"));

        // THEN — rows and the folder of the oldest report changed together with the new row, or not at all
        assertThat(Optional.ofNullable(thrown).map(error -> error.getClass().getSimpleName()))
            .as("failure passed to the caller").isEqualTo(Optional.ofNullable(failure));
        assertThat(rowsOf(path)).as("report rows, newest first").isEqualTo(expectedRows);
        assertThat(Files.exists(reportsDir.resolve(oldest.toString())))
            .as("folder of the report over the history limit is left")
            .isEqualTo(oldestFolderLeft);
    }

    ///// helpers /////

    private UUID givenReport(String path, String name, int ageDays, boolean active) throws Exception {
        final UUID uuid = UUID.randomUUID();
        repository.saveAndFlush(ReportEntity.builder()
            .uuid(uuid).path(path).url("http://localhost/" + uuid).buildUrl(name).level(1).active(active)
            .createdDateTime(LocalDateTime.now().minusDays(ageDays))
            .build());
        Files.createDirectory(reportsDir.resolve(uuid.toString()));
        return uuid;
    }

    private String rowsOf(String path) {
        return repository.findByPathOrderByCreatedDateTimeDesc(path).stream()
            .map(row -> row.getBuildUrl().replaceFirst("b{255}", "new") + (row.isActive() ? " active" : " inactive"))
            .collect(Collectors.joining(", "));
    }
}
