#!/bin/sh
set -eu

. ./env.sh

DATE_TAG=$(date +%Y%m%d_%H%M%S)
DUMP_FILE="$STANDBY_DUMP_DIR/${TARGET_DB}_$DATE_TAG.dump"
LOCAL_DUMP="$PRIMARY_DUMP_DIR/${TARGET_DB}_$DATE_TAG.dump"

mkdir -p "$PRIMARY_DUMP_DIR"
ssh "$STANDBY_SSH_USER@$STANDBY_HOST" "mkdir -p '$STANDBY_DUMP_DIR'"

ssh "$STANDBY_SSH_USER@$STANDBY_HOST" \
  "pg_dump -h 127.0.0.1 -p '$STANDBY_PORT' -U '$STANDBY_DB_SUPERUSER' -d '$TARGET_DB' -F c -f '$DUMP_FILE'"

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
