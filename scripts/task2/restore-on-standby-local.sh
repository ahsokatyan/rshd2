set -eu

. ./env.sh

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "test -f '$STANDBY_BACKUP_DIR/base.tar.gz'"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "test -f '$STANDBY_BACKUP_DIR/pg_wal.tar.gz'"

mkdir -p "$PRIMARY_BACKUP_DIR"
rsync -a --delete "$STANDBY_SSH_USER@$STANDBY_HOST:$STANDBY_BACKUP_DIR/" "$PRIMARY_BACKUP_DIR/"

pg_ctl -D "$PRIMARY_PGDATA" stop -m immediate >/dev/null 2>&1 || true
rm -rf "$PRIMARY_PGDATA"
mkdir -p "$PRIMARY_PGDATA"
tar -xzf "$PRIMARY_BACKUP_DIR/base.tar.gz" -C "$PRIMARY_PGDATA"
chmod 700 "$PRIMARY_PGDATA"

mkdir -p "$PRIMARY_WAL_DIR"
rm -rf "$PRIMARY_WAL_DIR"/*
if [ -e "$PRIMARY_PGDATA/pg_wal" ] || [ -L "$PRIMARY_PGDATA/pg_wal" ]; then
  rm -rf "$PRIMARY_PGDATA/pg_wal"
fi
ln -s "$PRIMARY_WAL_DIR" "$PRIMARY_PGDATA/pg_wal"
tar -xzf "$PRIMARY_BACKUP_DIR/pg_wal.tar.gz" -C "$PRIMARY_WAL_DIR"

: > "$PRIMARY_PGDATA/tablespace_map"
if [ -f "$PRIMARY_BACKUP_DIR/tablespaces.map" ]; then
  while IFS='|' read -r oid _oldpath; do
    [ -n "$oid" ] || continue
    ts_tar="$PRIMARY_BACKUP_DIR/$oid.tar.gz"
    [ -f "$ts_tar" ] || continue
    new_ts="$HOME/ts_primary_failover_$oid"
    rm -rf "$new_ts"
    mkdir -p "$new_ts"
    chmod 700 "$new_ts"
    tar -xzf "$ts_tar" -C "$new_ts"
    if [ -d "$new_ts/$oid" ] && [ -z "$(ls -d "$new_ts"/PG_* 2>/dev/null || true)" ]; then
      mv "$new_ts/$oid"/* "$new_ts/"
      rmdir "$new_ts/$oid"
    fi
    rm -f "$PRIMARY_PGDATA/pg_tblspc/$oid"
    ln -s "$new_ts" "$PRIMARY_PGDATA/pg_tblspc/$oid"
    printf "%s %s\n" "$oid" "$new_ts" >> "$PRIMARY_PGDATA/tablespace_map"
  done < "$PRIMARY_BACKUP_DIR/tablespaces.map"
fi

pg_ctl -D "$PRIMARY_PGDATA" -l "$PRIMARY_PGDATA/server.log" start

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -c "select now();"
if psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -Atqc "select 1 from pg_database where datname='$TARGET_DB'" | grep -q 1; then
  psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" -c "\dt" || true
  psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" \
    -c "select relname, n_live_tup from pg_stat_user_tables order by relname;" || true
else
  psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -c "\l+"
fi
