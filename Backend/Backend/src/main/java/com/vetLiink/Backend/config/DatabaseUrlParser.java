package com.vetLiink.Backend.config;

import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;

public final class DatabaseUrlParser {

    private DatabaseUrlParser() {}

    public static Map<String, String> parse(String databaseUrl) {
        if (databaseUrl == null || databaseUrl.isBlank()) {
            return null;
        }

        String normalized = databaseUrl
                .replaceFirst("^postgresql://", "pg-jdbc://")
                .replaceFirst("^postgres://", "pg-jdbc://");

        URI uri = URI.create(normalized);

        String host = uri.getHost();
        if (host == null || host.isBlank()) {
            throw new IllegalArgumentException("DATABASE_URL is missing a host");
        }

        int port = uri.getPort() > 0 ? uri.getPort() : 5432;
        String dbName = uri.getPath() == null ? "" : uri.getPath().replaceFirst("^/", "");
        if (dbName.isBlank()) {
            throw new IllegalArgumentException("DATABASE_URL is missing a database name");
        }

        String userInfo = uri.getUserInfo() == null ? "" : uri.getUserInfo();
        String username = userInfo.contains(":")
                ? userInfo.substring(0, userInfo.indexOf(':'))
                : userInfo;
        String password = userInfo.contains(":")
                ? userInfo.substring(userInfo.indexOf(':') + 1)
                : "";

        username = decode(username);
        password = decode(password);

        Map<String, String> props = new LinkedHashMap<>();
        props.put("DB_URL", "jdbc:postgresql://" + host + ":" + port + "/" + dbName);
        props.put("DB_USERNAME", username);
        props.put("DB_PASSWORD", password);
        return props;
    }

    private static String decode(String value) {
        return URLDecoder.decode(value, StandardCharsets.UTF_8);
    }
}
