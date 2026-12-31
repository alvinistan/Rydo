#!/usr/bin/env bash
# Saves the database and the private papers in a new folder:  backup.sh <folder for backups>
# DATABASE_URL such as postgresql://user:password@host:5432/marketplace, FILES_DIRECTORY as for the server.
# The papers stay encrypted. DATA_KEY is not saved here: keep it in another safe place, because without it they cannot be read.
set -euo pipefail
umask 077

: "${DATABASE_URL:?}"
target="${1:?The folder for backups is missing}/$(date -u +%Y-%m-%dT%H-%M-%SZ)"
mkdir -p "$(dirname "$target")"
mkdir "$target.unfinished"

# tiger and topology belong to extras of PostGIS that some database servers add to every database. The app does not use them.
pg_dump --dbname="$DATABASE_URL" --format=custom --no-owner --no-privileges \
  --exclude-schema='tiger*' --exclude-schema=topology --file="$target.unfinished/database.dump"
# After the database, so that every paper that the database knows is in the copy.
if [ -n "${FILES_DIRECTORY:-}" ] && [ -d "$FILES_DIRECTORY" ]; then
  tar -C "$FILES_DIRECTORY" -cf "$target.unfinished/files.tar" .
fi
(cd "$target.unfinished" && sha256sum -- * > SHA256SUMS)
# Only a complete backup has this name.
mv "$target.unfinished" "$target"
echo "$target"
