#!/bin/bash
set -euo pipefail

OWNER_PASSWORD="$(<"/run/secrets/db_owner_password")"
APP_PASSWORD="$(<"/run/secrets/db_app_password")"

psql -v ON_ERROR_STOP=1 \
    --dbname "$POSTGRES_DB" --username "$POSTGRES_USER" \
    -v db="$POSTGRES_DB" \
    -v owner_user="$DB_OWNER_USERNAME" -v owner_password="$OWNER_PASSWORD" \
    -v app_user="$DB_APP_USERNAME" -v app_password="$APP_PASSWORD" <<'EOSQL'

-- Owner role
CREATE ROLE :"owner_user" LOGIN PASSWORD :'owner_password';

-- App role
CREATE ROLE :"app_user" LOGIN PASSWORD :'app_password';

-- Change ownership to owner
ALTER DATABASE :"db" OWNER TO :"owner_user";
ALTER SCHEMA public OWNER TO :"owner_user";

-- Permissions
ALTER DEFAULT PRIVILEGES FOR ROLE :"owner_user" IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO :"app_user";
ALTER DEFAULT PRIVILEGES FOR ROLE :"owner_user" IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO :"app_user";

EOSQL