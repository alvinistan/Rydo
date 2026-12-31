#!/usr/bin/env bash
# Proves that a backup can be used: saves the database of DATABASE_URL, restores it into the empty database of RESTORE_URL
# and compares every row of every table, and all rules, indexes and triggers. Nobody may write to the first database meanwhile.
set -euo pipefail

: "${DATABASE_URL:?}" "${RESTORE_URL:?}"
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

describe() {
  psql "$1" -qAtv ON_ERROR_STOP=1 -c "SET timezone = 'UTC'" -c "
    SELECT format('SELECT %L, count(*), md5(coalesce(string_agg(md5(t::text), '''' ORDER BY md5(t::text)), '''')) FROM public.%I t;', tablename, tablename)
    FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename" > "$work/queries.sql"
  psql "$1" -qAtv ON_ERROR_STOP=1 -c "SET timezone = 'UTC'" -f "$work/queries.sql"
  psql "$1" -qAtv ON_ERROR_STOP=1 -c "
    SELECT 'rule', conrelid::regclass, conname, pg_get_constraintdef(oid) FROM pg_constraint WHERE connamespace = 'public'::regnamespace" -c "
    SELECT 'index', indexdef FROM pg_indexes WHERE schemaname = 'public'" -c "
    SELECT 'trigger', tgrelid::regclass, pg_get_triggerdef(pg_trigger.oid), tgenabled FROM pg_trigger JOIN pg_class c ON c.oid = tgrelid
      WHERE NOT tgisinternal AND c.relnamespace = 'public'::regnamespace" -c "
    SELECT 'function', p.oid::regprocedure, md5(prosrc) FROM pg_proc p WHERE pronamespace = 'public'::regnamespace
      AND NOT EXISTS (SELECT FROM pg_depend d WHERE d.classid = 'pg_proc'::regclass AND d.objid = p.oid AND d.deptype = 'e')"
}

started=$(date +%s)
backup=$("$here/backup.sh" "$work/backups")
saved=$(date +%s)
FILES_DIRECTORY="$work/files" DATABASE_URL="$RESTORE_URL" "$here/restore.sh" "$backup" > /dev/null
restored=$(date +%s)
describe "$DATABASE_URL" | LC_ALL=C sort > "$work/before"
describe "$RESTORE_URL" | LC_ALL=C sort > "$work/after"
diff "$work/before" "$work/after"
if [ -f "$backup/files.tar" ]; then
  diff -r "$FILES_DIRECTORY" "$work/files"
fi
if DATABASE_URL="$RESTORE_URL" FILES_DIRECTORY="$work/other" "$here/restore.sh" "$backup" 2>/dev/null; then
  echo "A database that is in use was not refused" >&2
  exit 1
fi
rows=$(grep -vE '^(rule|index|trigger|function)\|' "$work/before" | awk -F'|' '{n += $2} END {print n}')
echo "The restored copy is the same: $(grep -c . "$work/before") tables and rules, $rows rows. Backup $((saved - started)) s, restore $((restored - saved)) s, $(du -sh "$backup" | cut -f1)."
