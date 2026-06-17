#!/bin/sh
# Render provides DATABASE_URL as  postgres://user:password@host:port/db
# Spring Boot needs               jdbc:postgresql://host:port/db
# This script converts it automatically.

if [ -n "$DATABASE_URL" ] && [ -z "$DB_URL" ]; then
  # Strip the "postgres://" scheme and replace with jdbc:postgresql://
  # Original: postgres://user:pass@host:port/db
  # Target:   jdbc:postgresql://host:port/db
  STRIPPED=$(echo "$DATABASE_URL" | sed 's|^postgres://||')
  CREDENTIALS=$(echo "$STRIPPED" | cut -d'@' -f1)
  HOST_DB=$(echo "$STRIPPED" | cut -d'@' -f2)

  export DB_USERNAME=$(echo "$CREDENTIALS" | cut -d':' -f1)
  export DB_PASSWORD=$(echo "$CREDENTIALS" | cut -d':' -f2)
  export DB_URL="jdbc:postgresql://${HOST_DB}"
fi

exec java \
  -Dserver.port="${PORT:-8081}" \
  -Djava.security.egd=file:/dev/./urandom \
  -jar /app/app.jar
