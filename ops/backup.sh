#!/usr/bin/env bash
# MySQL backups of the campus database.
#
# From your machine (needs kubectl):
#   ops/backup.sh run               run the scheduled backup job now
#   ops/backup.sh local FILE        dump the database into a local .sql.gz file
# Inside the pods of the CronJob mysql-backup:
#   backup.sh dump DIR              write campus-<UTC time>.sql.gz into DIR
#   backup.sh upload DIR DEST       copy it to DEST (s3://bucket/path or a folder)
#
# The dump is made by app_ro, which can only read.
set -euo pipefail

NS="${NAMESPACE:-campus}"
DB="${DB_NAME:-campus}"
DUMP_OPTS=(--single-transaction --no-tablespaces --skip-triggers --set-gtid-purged=OFF)

usage() {
  echo "usage: $0 run | local FILE | dump DIR | upload DIR DEST" >&2
}

die() {
  echo "backup: $*" >&2
  exit 1
}

# A dump is good only if it unpacks and mysqldump reached its last line.
verify() {
  gzip -t "$1" || die "$1 is not a valid gzip file"
  last=$(gzip -dc "$1" | tail -n 1)
  [[ $last == *"Dump completed"* ]] || die "$1 is incomplete"
}

cmd_dump() {
  dir=$1
  file="$dir/$DB-$(date -u +%Y%m%dT%H%M%SZ).sql.gz"
  MYSQL_PWD=$(cat "${DB_PASSWORD_FILE:-/secrets/app-ro-password}") \
    mysqldump --host="${DB_HOST:-mysql}" --user="${DB_USER:-app_ro}" "${DUMP_OPTS[@]}" "$DB" |
    gzip >"$file"
  verify "$file"
  echo "dumped $file ($(wc -c <"$file") bytes)"
}

cmd_upload() {
  dir=$1
  dest=${2%/}
  found=0
  for file in "$dir"/*.sql.gz; do
    [ -f "$file" ] || continue
    found=1
    case "$dest" in
      s3://*) aws s3 cp --no-progress "$file" "$dest/" ;;
      *) mkdir -p "$dest" && cp "$file" "$dest/" ;;
    esac
    echo "stored $dest/$(basename "$file")"
  done
  [ "$found" = 1 ] || die "nothing to upload in $dir"
}

cmd_local() {
  file=$1
  [ ! -e "$file" ] || die "$file already exists"
  kubectl -n "$NS" exec mysql-0 -c mysql -- sh -c \
    "MYSQL_PWD=\$(cat /secrets/app-ro-password) mysqldump --user=app_ro ${DUMP_OPTS[*]} $DB" |
    gzip >"$file"
  verify "$file"
  echo "saved $file ($(wc -c <"$file") bytes)"
}

cmd_run() {
  job="mysql-backup-manual-$(date -u +%Y%m%d%H%M%S)"
  kubectl -n "$NS" create job "$job" --from=cronjob/mysql-backup
  if ! kubectl -n "$NS" wait --for=condition=complete "job/$job" --timeout=600s; then
    kubectl -n "$NS" logs "job/$job" --all-containers --tail=50 >&2 || true
    die "job $job did not complete"
  fi
  kubectl -n "$NS" logs "job/$job" --all-containers
}

case "${1:-}:$#" in
  run:1) cmd_run ;;
  local:2) cmd_local "$2" ;;
  dump:2) cmd_dump "$2" ;;
  upload:3) cmd_upload "$2" "$3" ;;
  -h:* | --help:*) usage ;;
  *)
    usage
    exit 2
    ;;
esac
