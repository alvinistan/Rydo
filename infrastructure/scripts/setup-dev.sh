#!/usr/bin/env bash
# Prepares an Ubuntu 24.04 machine for development. Safe to run again.
# Needs Java 21, Maven, Node.js 22 and pnpm, which the cloud environment already has.
set -euo pipefail

FLUTTER_HOME=${FLUTTER_HOME:-/opt/flutter}

as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }
as_postgres() { if [ "$(id -u)" = 0 ]; then su postgres -c "$1"; else sudo -u postgres sh -c "$1"; fi; }

echo "== PostgreSQL, PostGIS and Redis"
if ! dpkg -s postgresql-16-postgis-3 redis-server >/dev/null 2>&1; then
  as_root apt-get update -qq
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq postgresql-16 postgresql-16-postgis-3 redis-server >/dev/null
fi
as_root service postgresql start >/dev/null
redis-cli ping >/dev/null 2>&1 || as_root service redis-server start >/dev/null

echo "== Development databases"
as_postgres "psql -qtAc \"SELECT 1 FROM pg_roles WHERE rolname='marketplace'\"" | grep -q 1 ||
  as_postgres "psql -qc \"CREATE ROLE marketplace LOGIN PASSWORD 'marketplace'\""
for db in marketplace marketplace_test; do
  as_postgres "psql -qtAc \"SELECT 1 FROM pg_database WHERE datname='$db'\"" | grep -q 1 || as_postgres "createdb -O marketplace $db"
  as_postgres "psql -q $db -c 'SET client_min_messages=warning; CREATE EXTENSION IF NOT EXISTS postgis; CREATE EXTENSION IF NOT EXISTS btree_gist'"
done

"$(dirname "$0")/install-flutter.sh"

echo
echo "Ready. Add Flutter to your PATH:  export PATH=\"\$PATH:$FLUTTER_HOME/bin\""
