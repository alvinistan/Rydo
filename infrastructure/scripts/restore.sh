#!/usr/bin/env bash
# Puts a backup into an EMPTY database and an EMPTY folder:  restore.sh <folder of one backup>
# DATABASE_URL and FILES_DIRECTORY name the new places. It never replaces anything: a database with tables is refused.
# Only an administrator of the database server may add the extension postgis, so do that first, see setup-dev.sh.
set -euo pipefail
umask 077

: "${DATABASE_URL:?}"
backup="${1:?The folder of the backup is missing}"
(cd "$backup" && sha256sum --check --quiet SHA256SUMS)

tables=$(psql "$DATABASE_URL" -qAtc "SELECT count(*) FROM pg_tables WHERE schemaname = 'public' AND tablename <> 'spatial_ref_sys'")
if [ "$tables" != 0 ]; then
  echo "This database already has $tables tables. Restore into a new one." >&2
  exit 1
fi
if [ -f "$backup/files.tar" ]; then
  : "${FILES_DIRECTORY:?The backup has papers, so FILES_DIRECTORY is needed}"
  mkdir -p "$FILES_DIRECTORY"
  if [ -n "$(ls -A "$FILES_DIRECTORY")" ]; then
    echo "The folder $FILES_DIRECTORY is not empty." >&2
    exit 1
  fi
fi

# They also bring the table spatial_ref_sys with them.
for extension in postgis btree_gist pg_trgm; do
  psql "$DATABASE_URL" -qv ON_ERROR_STOP=1 -c "SET client_min_messages = warning" -c "CREATE EXTENSION IF NOT EXISTS $extension"
done
list=$(mktemp)
trap 'rm -f "$list"' EXIT
pg_restore --list "$backup/database.dump" | grep -vE ' (COMMENT - EXTENSION|EXTENSION -|TABLE DATA public spatial_ref_sys) ' > "$list"
pg_restore --dbname="$DATABASE_URL" --use-list="$list" --no-owner --no-privileges --single-transaction --exit-on-error "$backup/database.dump"
psql "$DATABASE_URL" -qc "ANALYZE" 2>/dev/null

if [ -f "$backup/files.tar" ]; then
  tar -C "$FILES_DIRECTORY" -xf "$backup/files.tar"
fi
echo "Restored $backup"
