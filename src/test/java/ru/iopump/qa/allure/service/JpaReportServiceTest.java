package ru.iopump.qa.allure.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.qameta.allure.entity.ExecutorInfo;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Named;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import ru.iopump.qa.allure.config.BrandingService;
import ru.iopump.qa.allure.entity.ReportEntity;
import ru.iopump.qa.allure.helper.AllureReportGenerator;
import ru.iopump.qa.allure.helper.ExecutorCiPlugin;
import ru.iopump.qa.allure.helper.ServeRedirectHelper;
import ru.iopump.qa.allure.properties.AllureProperties;
import ru.iopump.qa.allure.repo.JpaReportRepository;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.catchThrowable;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class JpaReportServiceTest {

    private static final String BASE_URL = "http://localhost:8080/";
    private static final String GENERATED_NAME = "Allure server generated \\d{4}-\\d{2}-\\d{2}T[\\d:.]+";

    private static final RuntimeException FAILURE = new IllegalStateException("broken step");
    private static final int HISTORY_LEVEL = 20;

    private final ReportEntity previousReport = ReportEntity.builder()
        .uuid(UUID.randomUUID()).path("main").level(HISTORY_LEVEL).active(true).build();

    @TempDir
    private Path tempDir;

    @Mock
    private JpaReportRepository repository;

    @Mock
    private AllureReportGenerator reportGenerator;

    @Mock
    private ServeRedirectHelper redirection;

    @Mock
    private ResultService resultService;

    @Mock
    private BrandingService branding;

    @ParameterizedTest(name = "name={0}, reportName={1}")
    @CsvSource(nullValues = "null", value = {
        "Jenkins, null, Jenkins, <uuid>",
        "Jenkins, ' ', Jenkins, <uuid>",
        "Jenkins, Nightly, Jenkins, Nightly",
        "null, null, " + GENERATED_NAME + ", <uuid>",
        "' ', Nightly, Remote executor, Nightly"
    })
    @DisplayName("should keep a supplied executor name and default only blank ones when a report is generated")
    void generate_keepsSuppliedExecutorName(String name, String reportName, String expectedName, String expectedReportName)
        throws IOException {
        // GIVEN — one result directory and executor info without build url and build name
        final Path resultDir = Files.createDirectory(tempDir.resolve("result"));
        final ExecutorInfo executorInfo = new ExecutorInfo().setName(name).setReportName(reportName);

        // WHEN — the report is generated
        final ReportEntity report = newService().generate("main", List.of(resultDir), false, executorInfo, BASE_URL);

        // THEN — executor.json and the build url, which falls back to the name, carry the expected values
        final ExecutorInfo written = new ObjectMapper()
            .readValue(resultDir.resolve(ExecutorCiPlugin.JSON_FILE_NAME).toFile(), ExecutorInfo.class);
        assertThat(written.getName())
            .as("executor name in executor.json")
            .matches(expectedName);
        assertThat(written.getReportName())
            .as("report name in executor.json")
            .isEqualTo(expectedReportName.replace("<uuid>", report.getUuid().toString()));
        assertThat(report.getBuildUrl())
            .as("build url of the report must be the executor name")
            .isEqualTo(written.getName());
    }

    @ParameterizedTest(name = "{0} fails")
    @MethodSource("failuresBeforeReportIsStored")
    @DisplayName("should keep all results and remove the temporary history when generation fails before the report is stored")
    void generate_failure_keepsResults(Consumer<JpaReportServiceTest> failure) throws IOException {
        // GIVEN — two results, a previous report with history, and one step that fails
        final List<Path> resultDirs = List.of(resultWithFile("first"), resultWithFile("second"));
        givenPreviousReportWithHistory();
        failure.accept(this);

        // WHEN — the report is generated with deletion of the results
        final Throwable thrown = catchThrowable(
            () -> newService().generate("main", resultDirs, true, null, BASE_URL));

        // THEN — the failure reaches the caller, every result file is still there, only the temporary history is gone
        assertThat(thrown).as("failure passed to the caller").isSameAs(FAILURE);
        assertThat(filesIn("results"))
            .as("result files after a failed generation")
            .containsExactly("first/" + ExecutorCiPlugin.JSON_FILE_NAME, "first/result.json", "second/result.json");
        assertThat(filesIn("reports/history")).as("temporary history files").isEmpty();
    }

    @Test
    @DisplayName("should delete the results and the temporary history when the report is stored")
    void generate_success_deletesResults() throws IOException {
        // GIVEN — two results and a previous report with history
        final List<Path> resultDirs = List.of(resultWithFile("first"), resultWithFile("second"));
        givenPreviousReportWithHistory();

        // WHEN — the report is generated with deletion of the results
        newService().generate("main", resultDirs, true, null, BASE_URL);

        // THEN — neither the result directories nor the temporary history are left
        assertThat(tempDir.resolve("results")).as("results directory after success").isEmptyDirectory();
        assertThat(filesIn("reports/history")).as("temporary history files").isEmpty();
    }

    ///// helpers /////

    private static Stream<Named<Consumer<JpaReportServiceTest>>> failuresBeforeReportIsStored() {
        return Stream.of(
            Named.of("generator", test ->
                when(test.reportGenerator.generate(any(), any(), any())).thenThrow(FAILURE)),
            Named.of("max history", test ->
                when(test.repository.findByPathOrderByCreatedDateTimeDesc("main"))
                    .thenReturn(List.of(test.previousReport)).thenThrow(FAILURE)),
            Named.of("save", test ->
                when(test.repository.saveAndFlush(any())).thenThrow(FAILURE))
        );
    }

    private void givenPreviousReportWithHistory() throws IOException {
        final Path history = tempDir.resolve("reports").resolve(previousReport.getUuid().toString()).resolve("history");
        Files.createDirectories(history);
        Files.writeString(history.resolve("history.json"), "{}");
        when(repository.findByPathOrderByCreatedDateTimeDesc("main")).thenReturn(List.of(previousReport));
    }

    private Path resultWithFile(String name) throws IOException {
        final Path dir = Files.createDirectories(tempDir.resolve("results").resolve(name));
        Files.writeString(dir.resolve("result.json"), "{}");
        return dir;
    }

    private List<String> filesIn(String directory) throws IOException {
        final Path root = tempDir.resolve(directory);
        try (Stream<Path> files = Files.walk(root)) {
            return files.filter(Files::isRegularFile).map(file -> root.relativize(file).toString()).sorted().toList();
        }
    }

    private JpaReportService newService() {
        final AllureProperties.Reports reports = new AllureProperties.Reports(tempDir.resolve("reports") + "/", "reports/", HISTORY_LEVEL);
        final AllureProperties properties = new AllureProperties(reports, null, null, null, null, null);
        return new JpaReportService(
            properties, new ObjectMapper(), repository, reportGenerator, redirection, resultService, branding);
    }
}
