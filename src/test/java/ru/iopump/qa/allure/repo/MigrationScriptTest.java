package ru.iopump.qa.allure.repo;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.core.io.FileSystemResource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;
import org.springframework.jdbc.datasource.init.ResourceDatabasePopulator;

import static org.assertj.core.api.Assertions.assertThat;

class MigrationScriptTest {

    private static final String TABLE_WITHOUT_COLUMN = "CREATE TABLE report_entity (path varchar(255) NOT NULL)";
    private static final String TABLE_WITH_COLUMN =
        "CREATE TABLE report_entity (path varchar(255) NOT NULL, build_url varchar(255) NOT NULL DEFAULT '')";

    @ParameterizedTest
    @ValueSource(strings = {TABLE_WITHOUT_COLUMN, TABLE_WITH_COLUMN})
    @DisplayName("should add build_url once and keep the rows when migration.sql runs twice")
    void migration_runsTwice(String createTable) {
        // GIVEN — a private in-memory database with one report
        final SingleConnectionDataSource dataSource = new SingleConnectionDataSource("jdbc:h2:mem:", true);
        try {
            final JdbcTemplate jdbc = new JdbcTemplate(dataSource);
            jdbc.execute(createTable);
            jdbc.update("INSERT INTO report_entity (path) VALUES ('main')");
            final ResourceDatabasePopulator migration =
                new ResourceDatabasePopulator(new FileSystemResource("migration.sql"));

            // WHEN — an operator runs the whole file two times
            migration.execute(dataSource);
            migration.execute(dataSource);

            // THEN — the column has its type and default, the old row got the default
            assertThat(jdbc.queryForList(
                "SELECT CONCAT_WS(' ', data_type, character_maximum_length, is_nullable, column_default) "
                    + "FROM information_schema.columns WHERE table_name = 'REPORT_ENTITY' AND column_name = 'BUILD_URL'",
                String.class))
                .as("type, length, nullability and default of build_url")
                .containsExactly("CHARACTER VARYING 255 NO ''");
            assertThat(jdbc.queryForList("SELECT path || ':' || build_url FROM report_entity", String.class))
                .as("rows of report_entity")
                .containsExactly("main:");
        } finally {
            dataSource.destroy();
        }
    }
}
