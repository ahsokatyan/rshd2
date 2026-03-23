#!/bin/sh
set -eu

. ./env.sh

mkdir -p "$PRIMARY_BACKUP_DIR"
rm -rf "$PRIMARY_BACKUP_DIR"/*

pg_basebackup \
  -p "$PRIMARY_PORT" \
  -U "$PRIMARY_DB_SUPERUSER" \
  -D "$PRIMARY_BACKUP_DIR" \
  -F t -z -X stream -P

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -At -F '|' \
  -c "select oid, pg_tablespace_location(oid) from pg_tablespace where spcname not in ('pg_default','pg_global') order by oid;" \
  > "$PRIMARY_BACKUP_DIR/tablespaces.map"

rsync -a --delete "$PRIMARY_BACKUP_DIR/" "$STANDBY_SSH_USER@$STANDBY_HOST:$STANDBY_BACKUP_DIR/"

# Validate that every DB placed in non-default tablespace exists in corresponding tablespace tar.
MISSING_FILE="$PRIMARY_BACKUP_DIR/.missing_tablespace_dirs"
rm -f "$MISSING_FILE"

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -At -F '|' \
  -c "select oid, datname, dattablespace from pg_database where dattablespace not in (0,1663) order by datname;" \
  > "$PRIMARY_BACKUP_DIR/.db_tablespaces.tmp"

while IFS='|' read -r dboid dbname tspoid; do
  [ -n "$dboid" ] || continue
  ts_tar="$PRIMARY_BACKUP_DIR/$tspoid.tar.gz"
  if [ ! -f "$ts_tar" ]; then
    echo "ERROR: tablespace archive not found: $ts_tar for DB $dbname($dboid)"
    echo 1 >> "$MISSING_FILE"
    continue
  fi
  if ! tar -tzf "$ts_tar" | grep -Eq "^PG_[^/]+/$dboid/$"; then
    echo "ERROR: DB directory PG_*/$dboid/ for $dbname not found in $ts_tar"
    echo 1 >> "$MISSING_FILE"
  fi
done < "$PRIMARY_BACKUP_DIR/.db_tablespaces.tmp"

rm -f "$PRIMARY_BACKUP_DIR/.db_tablespaces.tmp"

if [ -f "$MISSING_FILE" ]; then
  rm -f "$MISSING_FILE"
  echo "Base backup validation failed. Recheck primary DB/tablespace state and rerun stage 1."
  exit 1
fi
