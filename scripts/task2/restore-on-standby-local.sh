#!/bin/sh
set -eu

. ./env.sh

pg_ctl -D "$STANDBY_PGDATA" stop -m immediate >/dev/null 2>&1 || true
rm -rf "$STANDBY_PGDATA"
mkdir -p "$STANDBY_PGDATA"
tar -xzf "$STANDBY_BACKUP_DIR/base.tar.gz" -C "$STANDBY_PGDATA"
chmod 700 "$STANDBY_PGDATA"

mkdir -p "$STANDBY_WAL_DIR"
rm -rf "$STANDBY_WAL_DIR"/*
if [ -e "$STANDBY_PGDATA/pg_wal" ] || [ -L "$STANDBY_PGDATA/pg_wal" ]; then
  rm -rf "$STANDBY_PGDATA/pg_wal"
fi
ln -s "$STANDBY_WAL_DIR" "$STANDBY_PGDATA/pg_wal"
tar -xzf "$STANDBY_BACKUP_DIR/pg_wal.tar.gz" -C "$STANDBY_WAL_DIR"

cat > "$STANDBY_PGDATA/pg_hba.conf" <<HBA
local   all   all                   trust
host    all   all   127.0.0.1/32    trust
host    all   all   ::1/128         trust
HBA

: > "$STANDBY_PGDATA/tablespace_map"
while IFS='|' read -r oid _oldpath; do
  [ -n "$oid" ] || continue
  new_ts="$HOME/ts_standby_$oid"
  rm -rf "$new_ts"
  mkdir -p "$new_ts"
  chmod 700 "$new_ts"
  tar -xzf "$STANDBY_BACKUP_DIR/$oid.tar.gz" -C "$new_ts"
  if [ -d "$new_ts/$oid" ] && [ -z "$(ls -d "$new_ts"/PG_* 2>/dev/null || true)" ]; then
    mv "$new_ts/$oid"/* "$new_ts/"
    rmdir "$new_ts/$oid"
  fi
  rm -f "$STANDBY_PGDATA/pg_tblspc/$oid"
  ln -s "$new_ts" "$STANDBY_PGDATA/pg_tblspc/$oid"
  printf "%s %s\n" "$oid" "$new_ts" >> "$STANDBY_PGDATA/tablespace_map"
done < "$STANDBY_BACKUP_DIR/tablespaces.map"

pg_ctl -D "$STANDBY_PGDATA" -l "$STANDBY_PGDATA/server.log" start

psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres <<SQL
DO \$\$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '$STANDBY_DB_SUPERUSER') THEN
    EXECUTE format('CREATE ROLE %I LOGIN SUPERUSER', '$STANDBY_DB_SUPERUSER');
  END IF;
END
\$\$;
SQL

psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -c "select now();"
if psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -Atqc "select 1 from pg_database where datname='$TARGET_DB'" | grep -q 1; then
  if psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d "$TARGET_DB" -c "\dt"; then
    psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d "$TARGET_DB" \
      -c "select relname, n_live_tup from pg_stat_user_tables order by relname;"
  else
    echo "WARNING: $TARGET_DB exists in pg_database but cannot be opened; check tablespace directory mapping."
    psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -c "\l+"
  fi
else
  psql -h 127.0.0.1 -p "$STANDBY_PORT" -U "$STANDBY_DB_SUPERUSER" -d postgres -c "\l+"
fi
