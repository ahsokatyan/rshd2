#!/bin/sh
set -eu

. ./env.sh

TS_PATH=$(psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -At \
  -c "select pg_tablespace_location(oid) from pg_tablespace where spcname not in ('pg_default','pg_global') order by oid limit 1;")

if [ -z "$TS_PATH" ]; then
  echo "No user tablespace found."
  exit 1
fi

echo "Removing tablespace directory: $TS_PATH"
rm -rf "$TS_PATH"

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d postgres -c "\db+" || true
pg_ctl -D "$PRIMARY_PGDATA" restart || true
