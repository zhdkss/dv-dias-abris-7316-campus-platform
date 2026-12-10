#!/usr/bin/env bash
# Copies the secrets from Google Secret Manager into Kubernetes Secrets.
# Values are passed through private temporary files, never through arguments.
#
#   ops/sync-secrets.sh --init PROJECT   first add a random value to every
#                                        secret that has none, then copy
#   ops/sync-secrets.sh PROJECT          copy the latest versions
set -euo pipefail

PREFIX="dv-dias-abris-7316"
NAMES=(secret-key mysql-root-password mysql-admin-password mysql-app-rw-password
  mysql-app-ro-password clickhouse-admin-password clickhouse-analytics-password
  clickhouse-analyst-password grafana-admin-password)

usage() {
  echo "usage: $0 [--init] PROJECT_ID" >&2
}

init=0
if [ "${1:-}" = "--init" ]; then
  init=1
  shift
fi
case "${1:-}" in
  -h | --help)
    usage
    exit 0
    ;;
  "" | -*)
    usage
    exit 2
    ;;
esac
project=$1

umask 077
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 32+ characters with upper and lower case and a digit (database policy).
random_value() {
  printf 'Aa1%s' "$(openssl rand -hex 24)"
}

for name in "${NAMES[@]}"; do
  id="$PREFIX-$name"
  if [ "$init" = 1 ] && ! gcloud secrets versions access latest --secret="$id" --project="$project" >/dev/null 2>&1; then
    random_value | gcloud secrets versions add "$id" --data-file=- --project="$project" >/dev/null
    echo "added a value to $id"
  fi
  gcloud secrets versions access latest --secret="$id" --project="$project" >"$tmp/$name"
done

printf 'clickhouse://analytics:%s@clickhouse.campus.svc.cluster.local:8123/campus' \
  "$(cat "$tmp/clickhouse-analytics-password")" >"$tmp/clickhouse-url"

apply_secret() { # apply_secret <namespace> <name> <key=file>...
  local ns=$1 name=$2 pair args=()
  shift 2
  for pair in "$@"; do
    args+=("--from-file=${pair%%=*}=$tmp/${pair#*=}")
  done
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  kubectl -n "$ns" create secret generic "$name" "${args[@]}" --dry-run=client -o yaml |
    kubectl apply -f -
}

apply_secret campus mysql-secrets root-password=mysql-root-password \
  admin-password=mysql-admin-password app-rw-password=mysql-app-rw-password \
  app-ro-password=mysql-app-ro-password
apply_secret campus clickhouse-secrets admin-password=clickhouse-admin-password \
  analytics-password=clickhouse-analytics-password analyst-password=clickhouse-analyst-password
apply_secret campus campus-app-secrets SECRET_KEY=secret-key \
  DB_PASSWORD=mysql-app-rw-password CLICKHOUSE_URL=clickhouse-url
apply_secret monitoring grafana-admin admin-password=grafana-admin-password
