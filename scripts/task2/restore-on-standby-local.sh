#!/bin/sh
set -eu

. ./env.sh

# Verify backup exists on standby
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "test -f '$STANDBY_BACKUP_DIR/base.tar.gz'"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "test -f '$STANDBY_BACKUP_DIR/pg_wal.tar.gz'"

# WAL directory to create on the standby node
STANDBY_WALDIR_REMOTE="${STANDBY_HOME}/pg_wal_rshd2"

# Perform full restore directly on the standby node
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "bash -s" << EOF
set -eu

pg_ctl -D "$STANDBY_PGDATA" stop -m immediate >/dev/null 2>&1 || true

rm -rf "$STANDBY_PGDATA"
mkdir -p "$STANDBY_PGDATA"
tar -xzf "$STANDBY_BACKUP_DIR/base.tar.gz" -C "$STANDBY_PGDATA"
chmod 700 "$STANDBY_PGDATA"

mkdir -p "$STANDBY_WALDIR_REMOTE"
rm -rf "${STANDBY_WALDIR_REMOTE:?}"/*
if [ -e "$STANDBY_PGDATA/pg_wal" ] || [ -L "$STANDBY_PGDATA/pg_wal" ]; then
  rm -rf "$STANDBY_PGDATA/pg_wal"
fi
ln -s "$STANDBY_WALDIR_REMOTE" "$STANDBY_PGDATA/pg_wal"
tar -xzf "$STANDBY_BACKUP_DIR/pg_wal.tar.gz" -C "$STANDBY_WALDIR_REMOTE"

: > "$STANDBY_PGDATA/tablespace_map"
if [ -f "$STANDBY_BACKUP_DIR/tablespaces.map" ]; then
  while IFS='|' read -r oid _oldpath; do
    [ -n "\$oid" ] || continue
    ts_tar="$STANDBY_BACKUP_DIR/\${oid}.tar.gz"
    [ -f "\$ts_tar" ] || continue
    new_ts="${STANDBY_HOME}/ts_standby_failover_\${oid}"
    rm -rf "\$new_ts"
    mkdir -p "\$new_ts"
    chmod 700 "\$new_ts"
    tar -xzf "\$ts_tar" -C "\$new_ts"
    rm -f "$STANDBY_PGDATA/pg_tblspc/\${oid}"
    ln -s "\$new_ts" "$STANDBY_PGDATA/pg_tblspc/\${oid}"
    printf "%s %s\n" "\$oid" "\$new_ts" >> "$STANDBY_PGDATA/tablespace_map"
  done < "$STANDBY_BACKUP_DIR/tablespaces.map"
fi

pg_ctl -D "$STANDBY_PGDATA" -o "-p $STANDBY_PORT" -l "$STANDBY_PGDATA/server.log" start

psql -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -c "select now();"
if psql -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -Atqc \
    "select 1 from pg_database where datname='$TARGET_DB'" | grep -q 1; then
  psql -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d "$TARGET_DB" -c "\\dt" || true
  psql -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d "$TARGET_DB" \
    -c "select relname, n_live_tup from pg_stat_user_tables order by relname;" || true
else
  psql -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -c "\\l+"
fi
EOF
