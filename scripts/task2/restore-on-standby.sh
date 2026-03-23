#!/bin/sh
set -eu

. ./env.sh

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "pg_ctl -D '$STANDBY_PGDATA' stop -m immediate >/dev/null 2>&1 || true"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "rm -rf '$STANDBY_PGDATA' && mkdir -p '$STANDBY_PGDATA'"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "tar -xzf '$STANDBY_BACKUP_DIR/base.tar.gz' -C '$STANDBY_PGDATA'"

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "cat '$STANDBY_BACKUP_DIR/tablespaces.map'" | while IFS='|' read -r oid _oldpath; do
  [ -n "$oid" ] || continue
  new_ts="$STANDBY_HOME/ts_standby_$oid"
  ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "mkdir -p '$new_ts'"
  ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "tar -xzf '$STANDBY_BACKUP_DIR/$oid.tar.gz' -C '$new_ts'"
  ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "ln -sfn '$new_ts' '$STANDBY_PGDATA/pg_tblspc/$oid'"
done

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "printf \"restore_command = 'cp $STANDBY_ARCHIVE_DIR/%f %p'\n\" >> '$STANDBY_PGDATA/postgresql.auto.conf'"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "touch '$STANDBY_PGDATA/recovery.signal'"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "pg_ctl -D '$STANDBY_PGDATA' -l '$STANDBY_PGDATA/server.log' start"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "pg_ctl -D '$STANDBY_PGDATA' promote"

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "psql -p '$STANDBY_PORT' -U '$STANDBY_DB_SUPERUSER' -d postgres -c 'select now();'"
