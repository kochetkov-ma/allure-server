package ru.iopump.qa.allure.properties;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MutablePropertySources;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.env.SystemEnvironmentPropertySource;
import org.springframework.core.io.ClassPathResource;

import java.io.IOException;
import java.util.Arrays;
import java.util.Map;
import java.util.stream.Collectors;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.core.env.StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME;
import static org.springframework.core.env.StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME;

class CleanUpPropertiesTest {

    @ParameterizedTest(name = "application.yaml={0}, settings={1}")
    @CsvSource(emptyValue = "", value = {
        // application.yaml, settings, global age, rules, age of the first candidates
        "true, '', 90, manual_uploaded=30, 30",
        "true, ALLURE_CLEAN_PATHS_0_PATH=nightly, 90, nightly=90, 90",
        "true, ALLURE_CLEAN_PATHS_0_PATH=nightly ALLURE_CLEAN_AGE_DAYS=14, 14, nightly=14, 14",
        "true, ALLURE_CLEAN_PATHS_0_PATH=nightly ALLURE_CLEAN_PATHS_0_AGE_DAYS=10, 90, nightly=10, 10",
        "true, ALLURE_CLEAN_PATHS_0_PATH=nightly ALLURE_CLEAN_PATHS_0_AGE_DAYS=0, 90, nightly=0, 0",
        "false, '', 90, '', 90",
        "false, allure.clean.ageDays=0, 0, '', 0",
        "false, allure.clean.paths[0].path=nightly, 90, nightly=90, 90",
        "false, allure.clean.paths[0].path=nightly allure.clean.ageDays=14, 14, nightly=14, 14"
    })
    @DisplayName("should use the global age, 90 days by default, when a path rule has no age of its own")
    void bind_resolvesMissingAge(boolean shippedYaml, String settings, int globalAge, String rules, int minAge)
        throws IOException {
        // GIVEN — the environment of a server: its own settings, with or without the shipped application.yaml
        final MutablePropertySources sources = environmentOf(settings, shippedYaml);

        // WHEN — the settings are bound and written as JSON, like in the startup log
        final CleanUpProperties properties = new Binder(ConfigurationPropertySources.from(sources))
            .bindOrCreate("allure.clean", CleanUpProperties.class);
        final JsonNode json = new ObjectMapper().findAndRegisterModules().valueToTree(properties);

        // THEN — every age is resolved
        assertThat(Ages.of(json))
            .as("cleanup ages in the settings log")
            .isEqualTo(new Ages(globalAge, rules, minAge));
    }

    ///// helpers /////

    private static MutablePropertySources environmentOf(String settings, boolean shippedYaml) throws IOException {
        final Map<String, Object> variables = Arrays.stream(settings.split(" "))
            .filter(setting -> !setting.isEmpty())
            .map(setting -> setting.split("="))
            .collect(Collectors.toMap(pair -> pair[0], pair -> pair[1]));
        final MutablePropertySources sources = new StandardEnvironment().getPropertySources();
        sources.remove(SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME);
        sources.replace(SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME,
            new SystemEnvironmentPropertySource(SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME, variables));
        if (shippedYaml) {
            new YamlPropertySourceLoader().load("application.yaml", new ClassPathResource("application.yaml"))
                .forEach(sources::addLast);
        }
        return sources;
    }

    private record Ages(int global, String rules, int min) {

        private static Ages of(JsonNode json) {
            final StringBuilder rules = new StringBuilder();
            json.get("paths").forEach(rule ->
                rules.append(rule.get("path").asText()).append('=').append(rule.get("ageDays").asText()));
            return new Ages(json.get("ageDays").asInt(), rules.toString(), json.get("minAge").asInt());
        }
    }
}
