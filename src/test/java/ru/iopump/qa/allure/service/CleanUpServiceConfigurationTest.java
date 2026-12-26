package ru.iopump.qa.allure.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.scheduling.config.ScheduledTaskRegistrar;
import org.springframework.test.context.TestPropertySource;
import ru.iopump.qa.allure.entity.ReportEntity;
import ru.iopump.qa.allure.properties.AllureProperties;
import ru.iopump.qa.allure.properties.CleanUpProperties;
import ru.iopump.qa.allure.repo.JpaReportRepository;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import java.util.TimeZone;
import java.util.UUID;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;

@DataJpaTest
@TestPropertySource(properties = {
    "spring.jpa.hibernate.ddl-auto=create-drop"
})
class CleanUpServiceConfigurationTest {

    private static final int GLOBAL_AGE_DAYS = 90;
    private static final int PATH_AGE_DAYS = 30;
    private static final String PATH_WITH_RULE = "manual_uploaded";

    private final TimeZone originalZone = TimeZone.getDefault();

    @TempDir
    private Path reportsDir;

    @Autowired
    private JpaReportRepository repository;

    @Autowired
    private EntityManager entityManager;

    @AfterEach
    void restoreZone() {
        TimeZone.setDefault(originalZone);
    }

    @ParameterizedTest(name = "server zone {0}, data format {1} written in {2}")
    @CsvSource({
        "Pacific/Kiritimati, 1, UTC",
        "Pacific/Kiritimati, 0, Pacific/Kiritimati",
        "Etc/GMT+12, 1, UTC",
        "Etc/GMT+12, 0, Etc/GMT+12"
    })
    @DisplayName("should delete a report only after its configured age when the server zone is far from UTC")
    void cleanUp_deletesOnlyAfterConfiguredAge(String serverZone, int dataFormat, ZoneId writtenIn) throws IOException {
        // GIVEN — for the global age and for a path rule: a report one hour too young and one an hour too old
        TimeZone.setDefault(TimeZone.getTimeZone(serverZone));
        final Duration globalAge = Duration.ofDays(GLOBAL_AGE_DAYS);
        final Duration pathAge = Duration.ofDays(PATH_AGE_DAYS);
        final UUID youngGlobal = persistReport("main", dataFormat, writtenIn, globalAge.minusHours(1));
        final UUID youngPath = persistReport(PATH_WITH_RULE, dataFormat, writtenIn, pathAge.minusHours(1));
        persistReport("main", dataFormat, writtenIn, globalAge.plusHours(1));
        persistReport(PATH_WITH_RULE, dataFormat, writtenIn, pathAge.plusHours(1));
        entityManager.flush();
        entityManager.clear();

        // WHEN — the scheduled cleanup runs
        runScheduledCleanUp();

        // THEN — only the two young reports are left, as rows and as directories
        assertThat(repository.findAll().stream().map(ReportEntity::getUuid))
            .as("report rows after the cleanup")
            .containsExactlyInAnyOrder(youngGlobal, youngPath);
        assertThat(reportDirectories())
            .as("report directories after the cleanup")
            .containsExactlyInAnyOrder(youngGlobal.toString(), youngPath.toString());
    }

    ///// helpers /////

    private UUID persistReport(String path, int dataFormat, ZoneId writtenIn, Duration age) throws IOException {
        final UUID uuid = UUID.randomUUID();
        entityManager.persist(ReportEntity.builder()
            .uuid(uuid)
            .path(path)
            .url("http://localhost/" + uuid)
            .version(dataFormat)
            .createdDateTime(LocalDateTime.now(writtenIn).minus(age))
            .build());
        Files.createDirectory(reportsDir.resolve(uuid.toString()));
        return uuid;
    }

    private void runScheduledCleanUp() {
        final AllureProperties.Reports reports = new AllureProperties.Reports(reportsDir + "/", "reports/", 20);
        final CleanUpProperties cleanUp = new CleanUpProperties(false, LocalTime.MIDNIGHT, GLOBAL_AGE_DAYS,
            List.of(new CleanUpProperties.PathCleanUpItem(PATH_WITH_RULE, PATH_AGE_DAYS)));
        final ScheduledTaskRegistrar registrar = new ScheduledTaskRegistrar();
        new CleanUpServiceConfiguration(
            new AllureProperties(reports, null, null, null, null, null), cleanUp, repository, new ObjectMapper()
        ).configureTasks(registrar);
        registrar.getTriggerTaskList().getFirst().getRunnable().run();
    }

    private List<String> reportDirectories() throws IOException {
        try (Stream<Path> directories = Files.list(reportsDir)) {
            return directories.map(directory -> directory.getFileName().toString()).toList();
        }
    }
}
