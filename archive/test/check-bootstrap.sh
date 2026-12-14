#!/usr/bin/env bash
# Checks that Bootstrap database worked: role $APP_DB_USER exists, can log in, and owns database $APP_DB_NAME.
# Connects with the PG* environment variables (PGHOST, PGDATABASE, PGUSER, PGPASSWORD).
#
# Usage (from the repo root): bash pipelines/test/check-bootstrap.sh
set -euo pipefail

: "${APP_DB_NAME:?set APP_DB_NAME}" "${APP_DB_USER:?set APP_DB_USER}"

can_login="$(psql -X -v ON_ERROR_STOP=1 -v role="$APP_DB_USER" -tA <<'SQL'
SELECT rolcanlogin FROM pg_roles WHERE rolname = :'role';
SQL
)"
owner="$(psql -X -v ON_ERROR_STOP=1 -v db="$APP_DB_NAME" -tA <<'SQL'
SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname = :'db';
SQL
)"

failed=0
if [ "$can_login" != t ]; then
  echo "::error::Role $APP_DB_USER is missing or can't log in"
  failed=1
fi
if [ -z "$owner" ]; then
  echo "::error::Database $APP_DB_NAME is missing"
  failed=1
elif [ "$owner" != "$APP_DB_USER" ]; then
  echo "::error::Database $APP_DB_NAME is owned by $owner, not $APP_DB_USER"
  failed=1
fi
[ "$failed" -eq 0 ] && echo "Role $APP_DB_USER exists, can log in, and owns database $APP_DB_NAME"
exit "$failed"
