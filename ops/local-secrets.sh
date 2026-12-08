#!/usr/bin/env bash
# Creates the Secrets "mysql-secrets", "clickhouse-secrets" and
# "campus-app-secrets" in the campus namespace with random values, for trying
# the manifests on a local cluster.
# In the cloud the Secrets are created from Secret Manager instead.
set -euo pipefail

usage() {
  echo "usage: $0 [kubectl-context]" >&2
  echo "  Creates namespace campus and the three Secrets with random test values." >&2
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi

KUBECTL=(kubectl)
if [ -n "${1:-}" ]; then
  KUBECTL+=(--context "$1")
fi

# Meets the database policy: 16+ characters, upper and lower case, a digit.
db_password() {
  python3 -c 'import secrets; print("Aa1" + secrets.token_hex(14))'
}

app_rw_password=$(db_password)

"${KUBECTL[@]}" create namespace campus --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -

"${KUBECTL[@]}" -n campus create secret generic mysql-secrets \
  --from-literal=root-password="$(db_password)" \
  --from-literal=admin-password="$(db_password)" \
  --from-literal=app-rw-password="$app_rw_password" \
  --from-literal=app-ro-password="$(db_password)" \
  --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -

analytics_password=$(db_password)

"${KUBECTL[@]}" -n campus create secret generic clickhouse-secrets \
  --from-literal=admin-password="$(db_password)" \
  --from-literal=analytics-password="$analytics_password" \
  --from-literal=analyst-password="$(db_password)" \
  --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -

# The app connects to MySQL as app_rw and to ClickHouse as analytics.
"${KUBECTL[@]}" -n campus create secret generic campus-app-secrets \
  --from-literal=SECRET_KEY="$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')" \
  --from-literal=DB_PASSWORD="$app_rw_password" \
  --from-literal=CLICKHOUSE_URL="clickhouse://analytics:${analytics_password}@clickhouse.campus.svc.cluster.local:8123/campus" \
  --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -

"${KUBECTL[@]}" create namespace monitoring --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -
"${KUBECTL[@]}" -n monitoring create secret generic grafana-admin \
  --from-literal=admin-password="$(db_password)" \
  --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -

echo "secrets mysql-secrets, clickhouse-secrets and campus-app-secrets are ready"
