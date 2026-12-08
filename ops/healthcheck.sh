#!/usr/bin/env bash
# Checks the running service: the HTTP endpoints through URL and, with
# --cluster, the workloads and the last backup. Exits 1 if any check fails.
set -euo pipefail

NS="${NAMESPACE:-campus}"
failures=0

usage() {
  echo "usage: $0 [--cluster] URL    e.g. $0 --cluster http://203.0.113.10" >&2
}

check() { # check <label> <command...>
  local label=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS  $label"
  else
    echo "FAIL  $label"
    failures=$((failures + 1))
  fi
}

http_ok() {
  curl -fsS --max-time 5 "$1"
}

ready() { # ready <kind/name>
  kubectl -n "$NS" rollout status "$1" --timeout=10s
}

recent_backup() {
  local last
  last=$(kubectl -n "$NS" get cronjob mysql-backup -o jsonpath='{.status.lastSuccessfulTime}')
  [ -n "$last" ] || return 1
  # Daily schedule: allow 26 hours.
  [ $(($(date -u +%s) - $(date -u -d "$last" +%s))) -lt 93600 ]
}

cluster=0
if [ "${1:-}" = "--cluster" ]; then
  cluster=1
  shift
fi
case "${1:-}" in
  -h | --help)
    usage
    exit 0
    ;;
  http://* | https://*) url=${1%/} ;;
  *)
    usage
    exit 2
    ;;
esac
[ "$#" -eq 1 ] || {
  usage
  exit 2
}

check "GET /healthz" http_ok "$url/healthz"
check "GET /readyz (database and storage)" http_ok "$url/readyz"
check "GET /api/items" http_ok "$url/api/items?limit=1"

if [ "$cluster" = 1 ]; then
  check "deployment app is rolled out" ready deployment/app
  check "statefulset mysql is ready" ready statefulset/mysql
  check "statefulset clickhouse is ready" ready statefulset/clickhouse
  check "a backup succeeded in the last 26 hours" recent_backup
fi

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed" >&2
  exit 1
fi
echo "service is healthy"
