package ru.iopump.qa.allure.service;

import com.fasterxml.jackson.core.PrettyPrinter;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.qameta.allure.entity.ExecutorInfo;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Named;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import ru.iopump.qa.allure.config.BrandingService;
import ru.iopump.qa.allure.entity.ReportEntity;
import ru.iopump.qa.allure.helper.AllureReportGenerator;
import ru.iopump.qa.allure.helper.ExecutorCiPlugin;
import ru.iopump.qa.allure.helper.ServeRedirectHelper;
import ru.iopump.qa.allure.properties.AllureProperties;
import ru.iopump.qa.allure.repo.JpaReportRepository;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.catchThrowable;
import static org.junit.jupiter.params.provider.Arguments.arguments;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class JpaReportServiceTest {

    private static final String BASE_URL = "http://localhost:8080/";
    private static final String GENERATED_NAME = "Allure server generated \\d{4}-\\d{2}-\\d{2}T[\\d:.]+";

    private static final RuntimeException FAILURE = new IllegalStateException("broken step");
    private static final int HISTORY_LEVEL = 1;

    // Newest first, like the repository returns them: one report more than HISTORY_LEVEL keeps
    private final List<ReportEntity> olderReports = List.of(
        ReportEntity.builder().uuid(UUID.randomUUID()).path("main").level(HISTORY_LEVEL).active(true).build(),
        ReportEntity.builder().uuid(UUID.randomUUID()).path("main").build());

    @TempDir
    private Path tempDir;

    @Spy
    private ObjectMapper objectMapper = new ObjectMapper();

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
        final ReportEntity report = newService(HISTORY_LEVEL).generate("main", List.of(resultDir), false, executorInfo, BASE_URL);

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
    @DisplayName("should leave every file and the latest link as before when generation fails before the report is stored")
    void generate_failure_leavesEverythingAsBefore(Consumer<JpaReportServiceTest> failure) throws IOException {
        // GIVEN — two results, two older reports, one of them over the history limit, and one step that fails
        givenResultsAndOlderReports();
        failure.accept(this);
        final Map<String, String> before = files("");

        // WHEN — the report is generated with deletion of the results
        final Throwable thrown = catchThrowable(() -> generate(HISTORY_LEVEL));

        // THEN — the failure reaches the caller, no file is lost or left behind, the link is not touched
        assertThat(thrown).as("failure passed to the caller").isSameAs(FAILURE);
        assertThat(files("")).as("files after a failed generation").isEqualTo(before);
        verify(redirection, never()).mapRequestTo(any(), any());
    }

    @Test
    @DisplayName("should keep older reports and the latest link when an uploaded report cannot be saved")
    void uploadReport_failedSave_keepsOlderReports() throws IOException {
        // GIVEN — two older reports, one of them over the history limit, and a save that fails
        givenResultsAndOlderReports();
        when(repository.saveAndFlush(any())).thenThrow(FAILURE);
        final Map<String, String> before = files("");

        // WHEN — a report is uploaded
        final Throwable thrown = catchThrowable(() -> upload(HISTORY_LEVEL));

        // THEN — the failure reaches the caller, no older file is lost, the link is not touched
        assertThat(thrown).as("failure passed to the caller").isSameAs(FAILURE);
        assertThat(files("")).as("files after a failed upload").containsAllEntriesOf(before);
        verify(redirection, never()).mapRequestTo(any(), any());
    }

    @ParameterizedTest(name = "{0}, history level {1}")
    @MethodSource("waysToCreateReport")
    @DisplayName("should map the link and delete only reports over the history limit when the report is stored")
    void newReport_success_deletesOnlyTrimmedReports(ReportCreation creation, int historyLevel) throws IOException {
        // GIVEN — two results and two older reports with history
        givenResultsAndOlderReports();
        final Map<String, String> expected = files("reports");
        olderReports.stream().skip(historyLevel).forEach(report -> expected.remove(historyFile(report)));

        // WHEN — the report is created
        final ReportEntity created = creation.create(this, historyLevel);

        // THEN — the link leads to the new report, the older ones within the limit still have their history
        final String createdDir = "reports/" + created.getUuid();
        expected.put(createdDir + "/index.html", "new");
        assertThat(files("reports")).as("report files after success").isEqualTo(expected);
        verify(redirection).mapRequestTo("main", tempDir.resolve(createdDir).toString());
    }

    @Test
    @DisplayName("should delete the results when the report is stored")
    void generate_success_deletesResults() throws IOException {
        // GIVEN — two results and two older reports
        givenResultsAndOlderReports();

        // WHEN — the report is generated with deletion of the results
        generate(HISTORY_LEVEL);

        // THEN — no result directory is left
        assertThat(tempDir.resolve("results")).as("results directory after success").isEmptyDirectory();
    }

    ///// helpers /////

    @FunctionalInterface
    private interface ReportCreation {
        ReportEntity create(JpaReportServiceTest test, int historyLevel) throws IOException;
    }

    private static Stream<Arguments> waysToCreateReport() {
        final Named<ReportCreation> generated = Named.of("generated", JpaReportServiceTest::generate);
        final Named<ReportCreation> uploaded = Named.of("uploaded", JpaReportServiceTest::upload);
        return Stream.of(arguments(generated, 0), arguments(generated, 1), arguments(uploaded, 1));
    }

    private static Stream<Named<Consumer<JpaReportServiceTest>>> failuresBeforeReportIsStored() {
        return Stream.of(
            Named.of("executor file", test ->
                doThrow(FAILURE).when(test.objectMapper).writer(any(PrettyPrinter.class))),
            Named.of("generator", test ->
                when(test.reportGenerator.generate(any(), any(), any())).thenAnswer(call -> {
                    writeFile(call.getArgument(0, Path.class).resolve("index.html"), "partial");
                    throw FAILURE;
                })),
            Named.of("max history", test ->
                when(test.repository.findByPathOrderByCreatedDateTimeDesc("main"))
                    .thenReturn(test.olderReports).thenThrow(FAILURE)),
            Named.of("save", test ->
                when(test.repository.saveAndFlush(any())).thenThrow(FAILURE))
        );
    }

    private ReportEntity generate(int historyLevel) throws IOException {
        final List<Path> resultDirs = List.of(tempDir.resolve("results/first"), tempDir.resolve("results/second"));
        return newService(historyLevel).generate("main", resultDirs, true, null, BASE_URL);
    }

    private ReportEntity upload(int historyLevel) throws IOException {
        final Path unpacked = tempDir.resolve("reports").resolve(UUID.randomUUID().toString());
        writeFile(unpacked.resolve("index.html"), "new");
        when(resultService.unzipAndStore(any(), any())).thenReturn(unpacked);
        return newService(historyLevel).uploadReport("main", InputStream.nullInputStream(), null, BASE_URL);
    }

    private void givenResultsAndOlderReports() throws IOException {
        writeFile(tempDir.resolve("results/first/result.json"), "first");
        writeFile(tempDir.resolve("results/second/result.json"), "second");
        for (ReportEntity report : olderReports) {
            writeFile(tempDir.resolve(historyFile(report)), "history of " + report.getUuid());
        }
        when(repository.findByPathOrderByCreatedDateTimeDesc("main")).thenReturn(olderReports);
        lenient().when(reportGenerator.generate(any(), any(), anyString())).thenAnswer(call ->
            writeFile(call.getArgument(0, Path.class).resolve("index.html"), "new"));
    }

    private static String historyFile(ReportEntity report) {
        return "reports/" + report.getUuid() + "/history/history.json";
    }

    private static Path writeFile(Path file, String content) throws IOException {
        Files.createDirectories(file.getParent());
        return Files.writeString(file, content);
    }

    // Path and content of every file below; executor.json is left out, generation may write it into a result
    private Map<String, String> files(String directory) throws IOException {
        final Map<String, String> files = new TreeMap<>();
        try (Stream<Path> paths = Files.walk(tempDir.resolve(directory))) {
            for (Path file : paths.filter(Files::isRegularFile).toList()) {
                files.put(tempDir.relativize(file).toString(), Files.readString(file));
            }
        }
        files.keySet().removeIf(file -> file.endsWith(ExecutorCiPlugin.JSON_FILE_NAME));
        return files;
    }

    private JpaReportService newService(int historyLevel) {
        final AllureProperties.Reports reports = new AllureProperties.Reports(tempDir.resolve("reports") + "/", "reports/", historyLevel);
        final AllureProperties properties = new AllureProperties(reports, null, null, null, null, null);
        return new JpaReportService(
            properties, objectMapper, repository, reportGenerator, redirection, resultService, branding);
    }
}
