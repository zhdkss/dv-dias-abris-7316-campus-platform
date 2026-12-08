#!/bin/sh
# Creates the ClickHouse users, their privileges and the events table.
# Safe to run again: the first start of the pod runs it from
# /docker-entrypoint-initdb.d, and after a password rotation you run it with
#   kubectl -n campus exec clickhouse-0 -- /config/setup.sh
# Passwords are read from the mounted Secret and must not contain ' or \.
set -eu

secret() {
  value=$(cat "/secrets/$1")
  case "$value" in
    *\'* | *\\*)
      echo "secret $1 contains a quote or a backslash" >&2
      exit 1
      ;;
  esac
  printf '%s' "$value"
}

ADMIN_PW=$(secret admin-password)
ANALYTICS_PW=$(secret analytics-password)
ANALYST_PW=$(secret analyst-password)

ch() {
  clickhouse-client --host 127.0.0.1 --user admin --password "$ADMIN_PW" --multiquery "$@"
}

# analytics: the app. It creates and fills the events table and nothing else.
# analyst:   reads the events table (dashboards, queries). It cannot write.
ch <<SQL
CREATE DATABASE IF NOT EXISTS campus;

CREATE USER IF NOT EXISTS analytics IDENTIFIED WITH sha256_password BY '$ANALYTICS_PW';
CREATE USER IF NOT EXISTS analyst   IDENTIFIED WITH sha256_password BY '$ANALYST_PW';
ALTER USER analytics IDENTIFIED WITH sha256_password BY '$ANALYTICS_PW';
ALTER USER analyst   IDENTIFIED WITH sha256_password BY '$ANALYST_PW';

REVOKE ALL ON *.* FROM analytics;
REVOKE ALL ON *.* FROM analyst;
GRANT CREATE TABLE, INSERT, SELECT ON campus.events TO analytics;
GRANT SELECT ON campus.events TO analyst;
SQL

ch </config/schema.sql

echo "clickhouse users and the events table are in place"
