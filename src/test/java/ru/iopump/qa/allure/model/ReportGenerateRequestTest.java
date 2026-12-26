package ru.iopump.qa.allure.model;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class ReportGenerateRequestTest {

    @Test
    @DisplayName("should resolve the lower-case result folder when the UUID is sent in upper case")
    void getResultsAsPath_upperCaseUuid_resolvesStoredFolder() {
        // GIVEN — a request with one UUID in upper case; result folders are stored in lower case
        final ReportGenerateRequest request = new ReportGenerateRequest();
        request.setResults(List.of("1037F8BE-68FB-4756-98B6-779637AA4670"));

        // WHEN — the result paths are built
        final List<Path> paths = request.getResultsAsPath(Path.of("results"));

        // THEN — the path is the stored folder below the base directory
        assertThat(paths)
            .as("result directories of the request")
            .containsExactly(Path.of("results", "1037f8be-68fb-4756-98b6-779637aa4670"));
    }
}
