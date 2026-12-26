package ru.iopump.qa.allure.entity;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.time.LocalDateTime;
import java.util.TimeZone;

import static org.assertj.core.api.Assertions.assertThat;

class ReportEntityTest {

    private final TimeZone originalZone = TimeZone.getDefault();

    @AfterEach
    void restoreZone() {
        TimeZone.setDefault(originalZone);
    }

    @ParameterizedTest(name = "{0} in Lisbon is {1} UTC")
    @CsvSource({
        "2020-07-01T12:00:00, 2020-07-01T11:00:00",
        "2020-10-25T00:59:59, 2020-10-24T23:59:59",
        "2020-10-25T01:00:00, 2020-10-25T01:00:00",
        "2020-10-25T01:59:59, 2020-10-25T01:59:59",
        "2020-10-25T02:00:00, 2020-10-25T02:00:00",
        "2020-12-01T12:00:00, 2020-12-01T12:00:00"
    })
    @DisplayName("should convert to UTC with the later instant when an old-format time lies in the repeated hour")
    void getCreatedDateTime_oldFormat_convertsToUtc(LocalDateTime stored, LocalDateTime expectedUtc) {
        // GIVEN — a row of the old data format, written in the server zone; 01:00-02:00 occurs twice on 2020-10-25
        TimeZone.setDefault(TimeZone.getTimeZone("Europe/Lisbon"));
        final ReportEntity report = ReportEntity.builder().version(0).createdDateTime(stored).build();

        // WHEN — the creation time is read
        final LocalDateTime actual = report.getCreatedDateTime();

        // THEN — it is the expected UTC time
        assertThat(actual).as("creation time in UTC").isEqualTo(expectedUtc);
    }
}
