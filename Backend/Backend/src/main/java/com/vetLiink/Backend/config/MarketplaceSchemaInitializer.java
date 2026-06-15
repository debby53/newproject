package com.vetLiink.Backend.config;

import lombok.AllArgsConstructor;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

@Component
@AllArgsConstructor
public class MarketplaceSchemaInitializer implements ApplicationRunner {
    private final JdbcTemplate jdbcTemplate;

    @Override
    public void run(ApplicationArguments args) {
        ensureTextColumn("title");
        ensureTextColumn("description");
        ensureTextColumn("location");
        ensureTextColumn("image_url");
    }

    private void ensureTextColumn(String columnName) {
        Integer needsUpdate = jdbcTemplate.queryForObject(
                """
                SELECT COUNT(*)
                FROM information_schema.columns
                WHERE table_name = 'market_listings'
                  AND column_name = ?
                  AND data_type <> 'text'
                """,
                Integer.class,
                columnName
        );

        if (needsUpdate != null && needsUpdate > 0) {
            jdbcTemplate.execute("ALTER TABLE market_listings ALTER COLUMN " + columnName + " TYPE TEXT");
        }
    }
}
