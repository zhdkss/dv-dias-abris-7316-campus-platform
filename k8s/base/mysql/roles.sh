#!/bin/sh
# Sets up the MySQL password policy, the three roles and the schema.
# Safe to run again: the first start of the pod runs it from
# /docker-entrypoint-initdb.d, and after a password rotation you run it with
#   kubectl -n campus exec mysql-0 -- /config/roles.sh
# Passwords are read from the mounted Secret and must not contain ' or \.
set -eu

SOCKET=/var/run/mysqld/mysqld.sock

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

ROOT_PW=$(secret root-password)
ADMIN_PW=$(secret admin-password)
RW_PW=$(secret app-rw-password)
RO_PW=$(secret app-ro-password)

mysql_root() {
  mysql --protocol=socket --socket="$SOCKET" --user=root --password="$ROOT_PW" "$@"
}

# 1. Password policy (variant: minimum length 16, symbol not required).
#    MEDIUM also asks for upper and lower case letters and a digit.
installed=$(mysql_root -N -e "SELECT COUNT(*) FROM mysql.component WHERE component_urn = 'file://component_validate_password'")
if [ "$installed" = "0" ]; then
  mysql_root -e "INSTALL COMPONENT 'file://component_validate_password'"
fi
mysql_root <<SQL
SET PERSIST validate_password.length = 16;
SET PERSIST validate_password.policy = 'MEDIUM';
SET PERSIST validate_password.mixed_case_count = 1;
SET PERSIST validate_password.number_count = 1;
SET PERSIST validate_password.special_char_count = 0;
SQL

# 2. Roles. Privileges are revoked first, so running this again repairs drift.
mysql_root <<SQL
CREATE DATABASE IF NOT EXISTS campus CHARACTER SET utf8mb4;

CREATE USER IF NOT EXISTS 'admin'@'%'  IDENTIFIED BY '$ADMIN_PW';
CREATE USER IF NOT EXISTS 'app_rw'@'%' IDENTIFIED BY '$RW_PW' WITH MAX_USER_CONNECTIONS 50;
CREATE USER IF NOT EXISTS 'app_ro'@'%' IDENTIFIED BY '$RO_PW' WITH MAX_USER_CONNECTIONS 10;
ALTER USER 'admin'@'%'  IDENTIFIED BY '$ADMIN_PW';
ALTER USER 'app_rw'@'%' IDENTIFIED BY '$RW_PW';
ALTER USER 'app_ro'@'%' IDENTIFIED BY '$RO_PW';

REVOKE ALL PRIVILEGES, GRANT OPTION FROM 'admin'@'%', 'app_rw'@'%', 'app_ro'@'%';
GRANT ALL PRIVILEGES ON campus.* TO 'admin'@'%';
GRANT SELECT, INSERT, UPDATE, DELETE ON campus.* TO 'app_rw'@'%';
GRANT SELECT ON campus.* TO 'app_ro'@'%';
FLUSH PRIVILEGES;
SQL

# 3. Tables, created by admin.
mysql --protocol=socket --socket="$SOCKET" --user=admin --password="$ADMIN_PW" campus </config/schema.sql

echo "mysql roles, policy and schema are in place"
