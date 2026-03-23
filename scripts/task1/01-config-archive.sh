#!/bin/sh
set -eu

. ./env.sh

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "mkdir -p '$STANDBY_ARCHIVE_DIR' '$STANDBY_BACKUP_DIR' '$STANDBY_DUMP_DIR'"
mkdir -p "$PRIMARY_BACKUP_DIR" "$PRIMARY_DUMP_DIR"

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres <<SQL
ALTER SYSTEM SET wal_level = 'replica';
ALTER SYSTEM SET archive_mode = on;
ALTER SYSTEM SET archive_timeout = '60s';
ALTER SYSTEM SET archive_command = 'scp %p $STANDBY_SSH_USER@$STANDBY_HOST:$STANDBY_ARCHIVE_DIR/%f';
SQL

pg_ctl -D "$PRIMARY_PGDATA" restart

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -c "show wal_level;"
psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -c "show archive_mode;"
psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -c "show archive_command;"
