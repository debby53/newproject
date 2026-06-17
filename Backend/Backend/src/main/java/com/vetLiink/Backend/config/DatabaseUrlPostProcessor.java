package com.vetLiink.Backend.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;

import java.util.Map;

/**
 * Converts Render's DATABASE_URL into DB_URL / DB_USERNAME / DB_PASSWORD.
 * Always wins over bundled local defaults when DATABASE_URL is present.
 */
public class DatabaseUrlPostProcessor implements EnvironmentPostProcessor {

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        String databaseUrl = environment.getProperty("DATABASE_URL");
        if (databaseUrl == null || databaseUrl.isBlank()) {
            return;
        }

        try {
            Map<String, String> props = DatabaseUrlParser.parse(databaseUrl);
            if (props == null) {
                return;
            }

            environment.getPropertySources()
                    .addFirst(new MapPropertySource("renderDatabaseUrl", Map.copyOf(props)));

            System.out.println("[DatabaseUrlPostProcessor] Using DATABASE_URL host for DB_URL="
                    + props.get("DB_URL") + " user=" + props.get("DB_USERNAME"));
        } catch (Exception e) {
            throw new IllegalStateException("Failed to parse DATABASE_URL for deployment", e);
        }
    }
}
