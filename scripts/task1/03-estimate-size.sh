#!/bin/sh
set -eu

. ./env.sh

if [ ! -d "$PRIMARY_BACKUP_DIR" ]; then
  echo "Base backup directory not found: $PRIMARY_BACKUP_DIR"
  exit 1
fi

BASE_MB=$(du -sm "$PRIMARY_BACKUP_DIR" | awk '{print $1}')
DAILY_NEW_MB=250
DAILY_CHANGED_MB=700
DAYS=30
DAILY_WAL_MB=$((DAILY_NEW_MB + DAILY_CHANGED_MB))
MONTH_WAL_MB=$((DAILY_WAL_MB * DAYS))
TOTAL_MB=$((BASE_MB + MONTH_WAL_MB))

echo "Base backup size (MB): $BASE_MB"
echo "Estimated WAL per day (MB): $DAILY_WAL_MB"
echo "Estimated WAL per month (MB): $MONTH_WAL_MB"
echo "Estimated total after 30 days (MB): $TOTAL_MB"
echo "Estimated total after 30 days (GB): $((TOTAL_MB / 1024))"
