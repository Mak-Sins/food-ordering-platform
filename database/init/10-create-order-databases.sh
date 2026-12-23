#!/bin/sh
set -eu

: "${ONLINE_ORDER_DB:?ONLINE_ORDER_DB must be set}"
: "${ONLINE_ORDER_USER:?ONLINE_ORDER_USER must be set}"
: "${ONLINE_ORDER_PASSWORD:?ONLINE_ORDER_PASSWORD must be set}"
: "${IN_STORE_ORDER_DB:?IN_STORE_ORDER_DB must be set}"
: "${IN_STORE_ORDER_USER:?IN_STORE_ORDER_USER must be set}"
: "${IN_STORE_ORDER_PASSWORD:?IN_STORE_ORDER_PASSWORD must be set}"
: "${DELIVERY_DB:?DELIVERY_DB must be set}"
: "${DELIVERY_USER:?DELIVERY_USER must be set}"
: "${DELIVERY_PASSWORD:?DELIVERY_PASSWORD must be set}"
: "${POSTGRES_MONITORING_USER:?POSTGRES_MONITORING_USER must be set}"
: "${POSTGRES_MONITORING_PASSWORD:?POSTGRES_MONITORING_PASSWORD must be set}"

psql \
  --set ON_ERROR_STOP=1 \
  --username "$POSTGRES_USER" \
  --dbname "$POSTGRES_DB" \
  --set "platform_db=$POSTGRES_DB" \
  --set "online_db=$ONLINE_ORDER_DB" \
  --set "online_user=$ONLINE_ORDER_USER" \
  --set "online_password=$ONLINE_ORDER_PASSWORD" \
  --set "in_store_db=$IN_STORE_ORDER_DB" \
  --set "in_store_user=$IN_STORE_ORDER_USER" \
  --set "in_store_password=$IN_STORE_ORDER_PASSWORD" \
  --set "delivery_db=$DELIVERY_DB" \
  --set "delivery_user=$DELIVERY_USER" \
  --set "delivery_password=$DELIVERY_PASSWORD" \
  --set "monitoring_user=$POSTGRES_MONITORING_USER" \
  --set "monitoring_password=$POSTGRES_MONITORING_PASSWORD" <<'SQL'
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"platform_db" FROM PUBLIC;

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'online_user', :'online_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'online_user')
\gexec

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'in_store_user', :'in_store_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'in_store_user')
\gexec

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'delivery_user', :'delivery_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'delivery_user')
\gexec

SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'monitoring_user', :'monitoring_password')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'monitoring_user')
\gexec

ALTER ROLE :"monitoring_user" WITH LOGIN PASSWORD :'monitoring_password';
GRANT pg_monitor TO :"monitoring_user";

SELECT format('CREATE DATABASE %I OWNER %I', :'online_db', :'online_user')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'online_db')
\gexec

SELECT format('CREATE DATABASE %I OWNER %I', :'in_store_db', :'in_store_user')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'in_store_db')
\gexec

SELECT format('CREATE DATABASE %I OWNER %I', :'delivery_db', :'delivery_user')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'delivery_db')
\gexec

REVOKE CONNECT ON DATABASE :"online_db" FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"in_store_db" FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"delivery_db" FROM PUBLIC;
GRANT CONNECT ON DATABASE :"online_db" TO :"monitoring_user";
GRANT CONNECT ON DATABASE :"in_store_db" TO :"monitoring_user";
GRANT CONNECT ON DATABASE :"delivery_db" TO :"monitoring_user";

\connect :online_db
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

\connect :in_store_db
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

\connect :delivery_db
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
SQL
