#!/usr/bin/env bash
# Restores the campus database from a backup made by ops/backup.sh.
# SOURCE is a local .sql.gz file or a gs://bucket/path object (needs gcloud).
# The tables in the dump are dropped and created again, so --yes is required.
set -euo pipefail

NS="${NAMESPACE:-campus}"
DB="campus"

usage() {
  echo "usage: $0 --list gs://bucket/path   show the available backups" >&2
  echo "       $0 --yes SOURCE              replace the database with SOURCE" >&2
}

die() {
  echo "restore: $*" >&2
  exit 1
}

# Runs the mysql client in the database pod as admin.
admin_mysql() {
  kubectl -n "$NS" exec -i mysql-0 -c mysql -- sh -c \
    "MYSQL_PWD=\$(cat /secrets/admin-password) mysql --user=admin $* $DB"
}

case "${1:-}:$#" in
  --list:2)
    gcloud storage ls -l "$2"
    exit 0
    ;;
  --yes:2) source=$2 ;;
  -h:* | --help:*)
    usage
    exit 0
    ;;
  *)
    usage
    exit 2
    ;;
esac

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

case "$source" in
  gs://*) gcloud storage cp "$source" "$tmp/dump.sql.gz" ;;
  *)
    [ -f "$source" ] || die "no such file: $source"
    cp "$source" "$tmp/dump.sql.gz"
    ;;
esac

# Check the whole file before touching the database.
gzip -t "$tmp/dump.sql.gz" || die "$source is not a valid gzip file"
last=$(gzip -dc "$tmp/dump.sql.gz" | tail -n 1)
[[ $last == *"Dump completed"* ]] || die "$source is incomplete"

started=$(date +%s)
gzip -dc "$tmp/dump.sql.gz" | admin_mysql
echo "restored $source in $(($(date +%s) - started)) s"
echo "rows in items: $(echo 'SELECT COUNT(*) FROM items' | admin_mysql -N)"
