#!/bin/sh
# Convert Render's DATABASE_URL (postgres://user:pass@host:port/db)
# into the three vars Spring Boot needs: DB_URL, DB_USERNAME, DB_PASSWORD.
# Uses POSIX parameter expansion so it handles special chars in passwords.

if [ -n "$DATABASE_URL" ] && [ -z "$DB_URL" ]; then
  # Strip scheme (handles both postgres:// and postgresql://)
  stripped="${DATABASE_URL#postgres://}"
  stripped="${stripped#ql://}"   # remove leftover "ql://" if it was postgresql://

  # Split credentials (before last @) from host+db (after last @)
  credentials="${stripped%@*}"   # everything before the LAST @
  hostdb="${stripped##*@}"       # everything after  the LAST @

  export DB_USERNAME="${credentials%%:*}"   # before the first colon
  export DB_PASSWORD="${credentials#*:}"    # after  the first colon (keeps colons in password)
  export DB_URL="jdbc:postgresql://${hostdb}"
fi

exec java \
  -Dserver.port="${PORT:-8081}" \
  -Djava.security.egd=file:/dev/./urandom \
  -jar /app/app.jar
