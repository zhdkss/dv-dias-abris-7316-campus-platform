#!/usr/bin/env bash
# Proves the database rules inside the running pod mysql-0:
#   - app_ro can read but not write
#   - app_rw can write rows but not drop or alter tables
#   - admin can change the schema
#   - the password policy (16 characters, symbol not required) is enforced
# Exits non-zero if any rule does not hold.
set -euo pipefail

usage() {
  echo "usage: $0 [namespace]   (default: campus)" >&2
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi
if [ "$#" -gt 1 ]; then
  usage
  exit 2
fi

NS="${1:-campus}"
failures=0

# Runs a statement inside the pod as the given role; the password is read there.
sql() { # sql <role> <secret file> <statement>
  kubectl -n "$NS" exec mysql-0 -c mysql -- sh -c \
    "mysql --protocol=socket --user='$1' --password=\"\$(cat /secrets/$2)\" campus -e \"$3\"" 2>&1
}

expect_ok() { # expect_ok <label> <role> <secret file> <statement>
  if out=$(sql "$2" "$3" "$4"); then
    echo "PASS  $1"
  else
    echo "FAIL  $1 (expected success): $out"
    failures=$((failures + 1))
  fi
}

expect_denied() { # expect_denied <label> <role> <secret file> <statement>
  if out=$(sql "$2" "$3" "$4"); then
    echo "FAIL  $1 (expected an error but it worked)"
    failures=$((failures + 1))
  else
    echo "PASS  $1 -> $(echo "$out" | grep -m1 ERROR | cut -c1-110)"
  fi
}

echo "== privileges"
expect_ok     "app_ro can SELECT"            app_ro app-ro-password "SELECT COUNT(*) FROM items"
expect_denied "app_ro cannot INSERT"         app_ro app-ro-password "INSERT INTO items (title, description, created_at) VALUES ('x', '', NOW())"
expect_denied "app_ro cannot DELETE"         app_ro app-ro-password "DELETE FROM items"
expect_ok     "app_rw can INSERT"            app_rw app-rw-password "INSERT INTO items (title, description, created_at) VALUES ('check', '', NOW())"
expect_ok     "app_rw can DELETE"            app_rw app-rw-password "DELETE FROM items WHERE title = 'check'"
expect_denied "app_rw cannot DROP TABLE"     app_rw app-rw-password "DROP TABLE items"
expect_denied "app_rw cannot ALTER TABLE"    app_rw app-rw-password "ALTER TABLE items ADD COLUMN x INT"
expect_ok     "admin can ALTER TABLE"        admin  admin-password  "ALTER TABLE items ADD COLUMN probe INT; ALTER TABLE items DROP COLUMN probe"

echo "== password policy (variant: minimum 16, symbol not required)"
root_sql() {
  kubectl -n "$NS" exec mysql-0 -c mysql -- sh -c \
    "mysql --protocol=socket --user=root --password=\"\$(cat /secrets/root-password)\" -e \"$1\"" 2>&1
}
policy() { # policy <label> <password> <expected: ok|rejected>
  local out status=ok
  out=$(root_sql "CREATE USER 'policy_probe'@'localhost' IDENTIFIED BY '$2'") || status=rejected
  root_sql "DROP USER IF EXISTS 'policy_probe'@'localhost'" >/dev/null || true
  if [ "$status" = "$3" ]; then
    echo "PASS  $1 -> $status"
  else
    echo "FAIL  $1: expected $3, got $status: $out"
    failures=$((failures + 1))
  fi
}
policy "15 characters" "Abcdefgh1234567" rejected
policy "16 characters, no symbol" "Abcdefgh12345678" ok
policy "16 characters, no digit" "Abcdefghijklmnop" rejected
policy "16 characters, no uppercase" "abcdefgh12345678" rejected

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed" >&2
  exit 1
fi
echo "all database checks passed"
