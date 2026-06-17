package com.vetLiink.Backend.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;

import java.net.URI;
import java.util.HashMap;
import java.util.Map;

/**
 * Converts Render's DATABASE_URL (postgres://user:pass@host:port/db)
 * into the three properties Spring Boot expects: DB_URL, DB_USERNAME, DB_PASSWORD.
 * This runs before Spring processes application.properties so it is always reliable.
 */
public class DatabaseUrlPostProcessor implements EnvironmentPostProcessor {

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        String databaseUrl = environment.getProperty("DATABASE_URL");

        // Only activate if DATABASE_URL is set and DB_URL is NOT already set manually
        if (databaseUrl == null || databaseUrl.isBlank()) return;
        if (environment.getProperty("DB_URL") != null) return;

        try {
            // Normalise scheme so java.net.URI can parse it
            String normalized = databaseUrl
                    .replace("postgresql://", "pg-jdbc://")
                    .replace("postgres://",   "pg-jdbc://");

            URI uri = URI.create(normalized);

            String host     = uri.getHost();
            int    port     = uri.getPort() > 0 ? uri.getPort() : 5432;
            String dbName   = uri.getPath().replaceFirst("^/", "");
            String userInfo = uri.getUserInfo() == null ? "" : uri.getUserInfo();

            String username = userInfo.contains(":") ? userInfo.split(":", 2)[0] : userInfo;
            String password = userInfo.contains(":") ? userInfo.split(":", 2)[1] : "";

            String jdbcUrl = "jdbc:postgresql://" + host + ":" + port + "/" + dbName;

            Map<String, Object> props = new HashMap<>();
            props.put("DB_URL",      jdbcUrl);
            props.put("DB_USERNAME", username);
            props.put("DB_PASSWORD", password);

            environment.getPropertySources()
                    .addFirst(new MapPropertySource("renderDatabaseUrl", props));

            System.out.println("[DatabaseUrlPostProcessor] Converted DATABASE_URL → DB_URL=" + jdbcUrl
                    + " user=" + username);

        } catch (Exception e) {
            System.err.println("[DatabaseUrlPostProcessor] Failed to parse DATABASE_URL: " + e.getMessage());
        }
    }
}
