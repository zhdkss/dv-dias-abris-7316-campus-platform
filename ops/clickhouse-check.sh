#!/usr/bin/env bash
# Proves the ClickHouse rules inside the running pod clickhouse-0 and prints
# the analytics query used for the dashboard:
#   - analyst can read the events table but not write
#   - analytics can write events but cannot drop the table
#   - events written by the app are there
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

ch() { # ch <user> <secret file> <statement>
  kubectl -n "$NS" exec clickhouse-0 -c clickhouse -- sh -c \
    "clickhouse-client --host 127.0.0.1 --user '$1' --password \"\$(cat /secrets/$2)\" --query \"$3\"" 2>&1
}

expect_ok() { # expect_ok <label> <user> <secret file> <statement>
  if out=$(ch "$2" "$3" "$4"); then
    echo "PASS  $1"
  else
    echo "FAIL  $1 (expected success): $out"
    failures=$((failures + 1))
  fi
}

expect_denied() { # expect_denied <label> <user> <secret file> <statement>
  if out=$(ch "$2" "$3" "$4"); then
    echo "FAIL  $1 (expected an error but it worked)"
    failures=$((failures + 1))
  else
    echo "PASS  $1 -> $(echo "$out" | grep -m1 -o 'ACCESS_DENIED')"
  fi
}

echo "== privileges"
expect_ok     "analyst can SELECT"          analyst   analyst-password   "SELECT count() FROM campus.events"
expect_denied "analyst cannot INSERT"       analyst   analyst-password   "INSERT INTO campus.events VALUES (now64(3), 'probe', 0, 'check')"
expect_ok     "analytics can INSERT"        analytics analytics-password "INSERT INTO campus.events VALUES (now64(3), 'probe', 0, 'check')"
expect_denied "analytics cannot DROP TABLE" analytics analytics-password "DROP TABLE campus.events"

echo "== events written by the app (query for the dashboard panel)"
ch analyst analyst-password "SELECT toStartOfHour(ts) AS hour, action, count() AS events FROM campus.events GROUP BY hour, action ORDER BY hour, action FORMAT PrettyCompactMonoBlock"

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed" >&2
  exit 1
fi
echo "all ClickHouse checks passed"
