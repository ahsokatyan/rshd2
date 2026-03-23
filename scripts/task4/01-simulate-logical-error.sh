#!/bin/sh
set -eu

. ./env.sh

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" <<'SQL'
DO $$
DECLARE r record;
DECLARE txt_col text;
BEGIN
  FOR r IN
    SELECT schemaname, tablename
    FROM pg_tables
    WHERE schemaname = 'public'
    ORDER BY tablename
  LOOP
    BEGIN
      EXECUTE format('INSERT INTO %I.%I SELECT * FROM %I.%I LIMIT 3', r.schemaname, r.tablename, r.schemaname, r.tablename);
    EXCEPTION WHEN others THEN
      BEGIN
        SELECT c.column_name
        INTO txt_col
        FROM information_schema.columns c
        WHERE c.table_schema = r.schemaname
          AND c.table_name = r.tablename
          AND c.data_type IN ('text', 'character varying', 'character')
          AND c.is_nullable = 'NO'
          AND c.column_default IS NULL
        ORDER BY c.ordinal_position
        LIMIT 1;

        IF txt_col IS NOT NULL THEN
          EXECUTE format(
            'INSERT INTO %I.%I (%I) SELECT %L || g FROM generate_series(1,3) g',
            r.schemaname, r.tablename, txt_col, 'lab4_row_'
          );
        ELSE
          EXECUTE format('INSERT INTO %I.%I DEFAULT VALUES', r.schemaname, r.tablename);
          EXECUTE format('INSERT INTO %I.%I DEFAULT VALUES', r.schemaname, r.tablename);
        END IF;
      EXCEPTION WHEN others THEN
        RAISE NOTICE 'skip insert for %.%', r.schemaname, r.tablename;
      END;
    END;
  END LOOP;
END $$;
SQL

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" -c "select now() as before_drop_time;"

DROP_SQL=$(psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" -At \
  -c "select format('drop table if exists %I.%I cascade;', schemaname, tablename) from pg_tables where schemaname='public' order by tablename limit 2;")

if [ -n "$DROP_SQL" ]; then
  printf "%s\n" "$DROP_SQL" | psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB"
fi

psql -p "$PRIMARY_PORT" -U "$PRIMARY_DB_SUPERUSER" -d "$TARGET_DB" -c "\dt"
