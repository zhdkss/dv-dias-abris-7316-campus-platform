#!/usr/bin/env bash
# Copies the secrets from AWS Secrets Manager into Kubernetes Secrets.
# Runs on the k3s server node (ops/aws-run.sh 'ops/sync-secrets.sh').
# Values are passed through private temporary files, never through arguments.
#
#   ops/sync-secrets.sh --init   first add a random value to every secret that
#                                has none, then copy
#   ops/sync-secrets.sh          copy the current versions
set -euo pipefail

PREFIX="dv-dias-abris-7316"
NAMES=(secret-key mysql-root-password mysql-admin-password mysql-app-rw-password
  mysql-app-ro-password clickhouse-admin-password clickhouse-analytics-password
  clickhouse-analyst-password grafana-admin-password)

usage() {
  echo "usage: $0 [--init]" >&2
}

init=0
case "${1:-}:$#" in
  :0) ;;
  --init:1) init=1 ;;
  -h:* | --help:*)
    usage
    exit 0
    ;;
  *)
    usage
    exit 2
    ;;
esac
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-ap-southeast-2}"

get_secret() {
  aws secretsmanager get-secret-value --secret-id "$1" --query SecretString --output text
}

umask 077
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 32+ characters with upper and lower case and a digit (database policy).
random_value() {
  printf 'Aa1%s' "$(openssl rand -hex 24)"
}

for name in "${NAMES[@]}"; do
  id="$PREFIX-$name"
  if [ "$init" = 1 ] && ! get_secret "$id" >/dev/null 2>&1; then
    random_value >"$tmp/new"
    aws secretsmanager put-secret-value --secret-id "$id" --secret-string "file://$tmp/new" >/dev/null
    echo "added a value to $id"
  fi
  value=$(get_secret "$id")
  printf '%s' "$value" >"$tmp/$name"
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
