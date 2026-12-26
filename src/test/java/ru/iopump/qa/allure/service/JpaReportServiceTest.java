package ru.iopump.qa.allure.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.qameta.allure.entity.ExecutorInfo;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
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

import static org.assertj.core.api.Assertions.assertThat;

@ExtendWith(MockitoExtension.class)
class JpaReportServiceTest {

    private static final String BASE_URL = "http://localhost:8080/";
    private static final String GENERATED_NAME = "Allure server generated \\d{4}-\\d{2}-\\d{2}T[\\d:.]+";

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

    ///// helpers /////

    private JpaReportService newService() {
        final AllureProperties.Reports reports = new AllureProperties.Reports(tempDir.resolve("reports") + "/", "reports/", 20);
        final AllureProperties properties = new AllureProperties(reports, null, null, null, null, null);
        return new JpaReportService(
            properties, new ObjectMapper(), repository, reportGenerator, redirection, resultService, branding);
    }
}
