#!/bin/sh
set -eu

: "${ONLINE_ORDER_DB:?ONLINE_ORDER_DB must be set}"
: "${ONLINE_ORDER_USER:?ONLINE_ORDER_USER must be set}"
: "${ONLINE_ORDER_PASSWORD:?ONLINE_ORDER_PASSWORD must be set}"
: "${IN_STORE_ORDER_DB:?IN_STORE_ORDER_DB must be set}"
: "${IN_STORE_ORDER_USER:?IN_STORE_ORDER_USER must be set}"
: "${IN_STORE_ORDER_PASSWORD:?IN_STORE_ORDER_PASSWORD must be set}"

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
  --set "in_store_password=$IN_STORE_ORDER_PASSWORD" <<'SQL'
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"platform_db" FROM PUBLIC;

CREATE ROLE :"online_user" LOGIN PASSWORD :'online_password';
CREATE ROLE :"in_store_user" LOGIN PASSWORD :'in_store_password';

CREATE DATABASE :"online_db" OWNER :"online_user";
CREATE DATABASE :"in_store_db" OWNER :"in_store_user";

REVOKE CONNECT ON DATABASE :"online_db" FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"in_store_db" FROM PUBLIC;
SQL
