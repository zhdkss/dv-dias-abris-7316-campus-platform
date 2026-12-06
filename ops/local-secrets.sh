#!/usr/bin/env bash
# Creates the Secret "campus-app-secrets" in the campus namespace with random
# values, for trying the manifests on a local cluster. In the cloud the Secret
# is created from Secret Manager instead (see the secrets issue).
set -euo pipefail

usage() {
  echo "usage: $0 [kubectl-context]" >&2
  echo "  Creates namespace campus and Secret campus-app-secrets with random test values." >&2
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi

KUBECTL=(kubectl)
if [ -n "${1:-}" ]; then
  KUBECTL+=(--context "$1")
fi

random() {
  python3 -c 'import secrets; print(secrets.token_urlsafe(48))'
}

"${KUBECTL[@]}" create namespace campus --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -
"${KUBECTL[@]}" -n campus create secret generic campus-app-secrets \
  --from-literal=SECRET_KEY="$(random)" \
  --from-literal=DB_PASSWORD="$(random)" \
  --from-literal=CLICKHOUSE_URL="" \
  --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -
echo "secret campus-app-secrets is ready"
