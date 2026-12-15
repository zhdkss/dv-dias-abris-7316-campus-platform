#!/usr/bin/env bash
# Rotates the password of app_rw, the database user of the app:
# new version in Secret Manager -> Kubernetes Secrets -> MySQL -> restart app.
# Between the MySQL change and the restart, new database connections of the old
# pods fail for a few seconds.
set -euo pipefail

PREFIX="dv-dias-abris-7316"

usage() {
  echo "usage: $0" >&2
}

case "${1:-}:$#" in
  :0) ;;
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
here=$(cd "$(dirname "$0")" && pwd)

new="Aa1$(openssl rand -hex 24)"
umask 077
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
printf '%s' "$new" >"$tmp"
aws secretsmanager put-secret-value --secret-id "$PREFIX-mysql-app-rw-password" \
  --secret-string "file://$tmp" >/dev/null
echo "new version added to Secrets Manager"
bash "$here/sync-secrets.sh"

# The kubelet refreshes mounted Secrets with a delay of up to about a minute.
echo "waiting for the database pod to see the new value"
for _ in $(seq 1 36); do
  seen=$(MSYS_NO_PATHCONV=1 kubectl -n campus exec mysql-0 -c mysql -- cat /secrets/app-rw-password)
  [ "$seen" = "$new" ] && break
  sleep 5
done
[ "$seen" = "$new" ] || {
  echo "rotate: the pod still has the old value" >&2
  exit 1
}

MSYS_NO_PATHCONV=1 kubectl -n campus exec mysql-0 -c mysql -- /config/roles.sh
kubectl -n campus rollout restart deployment/app
kubectl -n campus rollout status deployment/app --timeout=300s
echo "rotation done"
