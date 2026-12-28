#!/usr/bin/env bash
# Prepares an Ubuntu 24.04 machine for development. Safe to run again.
# Needs Java 21, Maven, Node.js 22 and pnpm, which the cloud environment already has.
set -euo pipefail

FLUTTER_VERSION=3.50.4
FLUTTER_SHA256=42e2c5ae1fb14b1653570b17d5f7b30d11cc3fb412d03e695ef8150bb8abf468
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

echo "== Flutter $FLUTTER_VERSION"
if [ "$(cat "$FLUTTER_HOME/.installed-version" 2>/dev/null)" != "$FLUTTER_VERSION" ]; then
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/flutter.tar.xz" \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  echo "$FLUTTER_SHA256  $tmp/flutter.tar.xz" | sha256sum -c --quiet
  mkdir "$tmp/out"
  tar xJf "$tmp/flutter.tar.xz" -C "$tmp/out"
  if [ -e "$FLUTTER_HOME" ]; then
    echo "$FLUTTER_HOME holds another version. Move it away or set FLUTTER_HOME, then run this again." >&2
    exit 1
  fi
  as_root mkdir -p "$(dirname "$FLUTTER_HOME")"
  as_root mv "$tmp/out/flutter" "$FLUTTER_HOME"
  echo "$FLUTTER_VERSION" | as_root tee "$FLUTTER_HOME/.installed-version" >/dev/null
  rm -r "$tmp"
fi
git config --global --get-all safe.directory | grep -qx "$FLUTTER_HOME" || git config --global --add safe.directory "$FLUTTER_HOME"

echo
echo "Ready. Add Flutter to your PATH:  export PATH=\"\$PATH:$FLUTTER_HOME/bin\""
