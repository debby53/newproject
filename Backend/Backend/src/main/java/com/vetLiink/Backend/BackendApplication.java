package com.vetLiink.Backend;

import com.vetLiink.Backend.config.DatabaseUrlParser;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.security.autoconfigure.UserDetailsServiceAutoConfiguration;

import java.util.Map;

@SpringBootApplication(exclude = UserDetailsServiceAutoConfiguration.class)
public class BackendApplication {

	public static void main(String[] args) {
		applyDatabaseUrlFromEnvironment();
		SpringApplication.run(BackendApplication.class, args);
	}

	private static void applyDatabaseUrlFromEnvironment() {
		String databaseUrl = System.getenv("DATABASE_URL");
		Map<String, String> props = DatabaseUrlParser.parse(databaseUrl);
		if (props == null) {
			return;
		}

		props.forEach((key, value) -> {
			System.setProperty(key, value);
			System.out.println("[BackendApplication] Set " + key + " from DATABASE_URL");
		});
	}

}
