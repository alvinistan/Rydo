#!/usr/bin/env bash
# Installs the Flutter version this repository uses. Used by setup-dev.sh and by CI. Safe to run again.
set -euo pipefail

FLUTTER_VERSION=3.50.4
FLUTTER_SHA256=42e2c5ae1fb14b1653570b17d5f7b30d11cc3fb412d03e695ef8150bb8abf468
FLUTTER_HOME=${FLUTTER_HOME:-/opt/flutter}

as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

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
  chmod 755 "$tmp/out"
  as_root mkdir -p "$(dirname "$FLUTTER_HOME")"
  as_root mv "$tmp/out/flutter" "$FLUTTER_HOME"
  echo "$FLUTTER_VERSION" | as_root tee "$FLUTTER_HOME/.installed-version" >/dev/null
  rm -r "$tmp"
fi
git config --global --get-all safe.directory | grep -qx "$FLUTTER_HOME" || git config --global --add safe.directory "$FLUTTER_HOME"
