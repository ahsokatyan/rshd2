#!/bin/sh

# Primary node
export PRIMARY_HOST="${PRIMARY_HOST:-pg136}"
export PRIMARY_SSH_USER="${PRIMARY_SSH_USER:-postgres2}"
export PRIMARY_DB_SUPERUSER="${PRIMARY_DB_SUPERUSER:-postgres2}"
export PRIMARY_PGDATA="${PRIMARY_PGDATA:-$HOME/mtx89}"
export PRIMARY_PORT="${PRIMARY_PORT:-9909}"

# Standby node
export STANDBY_HOST="${STANDBY_HOST:-pg135}"
export STANDBY_SSH_USER="${STANDBY_SSH_USER:-postgres3}"
export STANDBY_DB_SUPERUSER="${STANDBY_DB_SUPERUSER:-$PRIMARY_DB_SUPERUSER}"
export STANDBY_PGDATA="${STANDBY_PGDATA:-$HOME/mtx89_standby}"
export STANDBY_PORT="${STANDBY_PORT:-9909}"

# Backup and restore paths
export PRIMARY_BACKUP_DIR="${PRIMARY_BACKUP_DIR:-$HOME/basebackup_rshd2}"
export PRIMARY_DUMP_DIR="${PRIMARY_DUMP_DIR:-$HOME/dumps_rshd2}"
export PRIMARY_WAL_DIR="${PRIMARY_WAL_DIR:-$HOME/zqm20}"
export STANDBY_HOME="${STANDBY_HOME:-/var/db/$STANDBY_SSH_USER}"
export STANDBY_ARCHIVE_DIR="${STANDBY_ARCHIVE_DIR:-$STANDBY_HOME/wal_archive_rshd2}"
export STANDBY_BACKUP_DIR="${STANDBY_BACKUP_DIR:-$STANDBY_HOME/basebackup_rshd2}"
export STANDBY_DUMP_DIR="${STANDBY_DUMP_DIR:-$STANDBY_HOME/dumps_rshd2}"
export STANDBY_WAL_DIR="${STANDBY_WAL_DIR:-$HOME/zqm20_standby}"

# Lab2 target DB for stage 4 (adjust if needed)
export TARGET_DB="${TARGET_DB:-coolorangecity}"
