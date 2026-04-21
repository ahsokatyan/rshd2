#!/bin/sh
set -eu

. ./env.sh

MARKER_FILE="$PRIMARY_DUMP_DIR/${TARGET_DB}_latest_pre_drop_dump.txt"

mkdir -p "$PRIMARY_DUMP_DIR"

if [ ! -f "$MARKER_FILE" ]; then
  echo "Pre-drop dump marker not found: $MARKER_FILE"
  echo "Run scripts/task4/01-simulate-logical-error.sh first."
  exit 1
fi

DUMP_FILE=$(cat "$MARKER_FILE")
if [ -z "$DUMP_FILE" ]; then
  echo "Pre-drop dump marker is empty: $MARKER_FILE"
  exit 1
fi

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "test -f '$DUMP_FILE'"

LOCAL_DUMP="$PRIMARY_DUMP_DIR/$(basename "$DUMP_FILE")"
scp "$STANDBY_SSH_USER@$STANDBY_HOST:$DUMP_FILE" "$LOCAL_DUMP"

pg_restore \
  -p "$PRIMARY_PORT" \
  -U "$PRIMARY_DB_SUPERUSER" \
  -d "$TARGET_DB" \
  --clean \
  --if-exists \
  --no-owner \
  --no-privileges \
  "$LOCAL_DUMP"

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" -c "\dt"
