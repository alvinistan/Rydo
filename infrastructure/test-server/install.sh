#!/usr/bin/env bash
# Installs the version in this folder on the test server. Runs as root:  install.sh <name of the version>
# Saves the data first. If the new version does not start, the one before comes back.
set -euo pipefail

version="${1:?The name of the version is missing}"
[[ "$version" =~ ^[0-9a-f]{7,40}$ ]] || { echo "Not a version: $version" >&2; exit 1; }
here=$(cd "$(dirname "$0")/.." && pwd)
"$here/setup/setup.sh"

home=/opt/marketplace
before=$(readlink "$home/current" || true)
[ -z "$before" ] || marketplace-test backup

rm -rf "$home/releases/$version.new"
cp -R "$here" "$home/releases/$version.new"
chmod -R a+rX "$home/releases/$version.new"
if [ "$before" != "releases/$version" ]; then
  rm -rf "$home/releases/$version"
  mv "$home/releases/$version.new" "$home/releases/$version"
else
  rm -rf "$home/releases/$version.new"
fi

start() {
  ln -sfn "$1" "$home/current.new"
  mv -T "$home/current.new" "$home/current"
  systemctl restart marketplace
  for _ in $(seq 90); do
    sleep 2
    if curl -sf http://127.0.0.1:8080/actuator/health/readiness > /dev/null; then
      return 0
    fi
  done
  return 1
}

if ! start "releases/$version"; then
  journalctl -u marketplace -n 30 --no-pager -o cat | cut -c1-400 >&2 || true
  if [ -n "$before" ] && [ "$before" != "releases/$version" ]; then
    # A changed database stays changed. If the old version cannot use it, restore the backup, see README.md.
    start "$before" && echo "Version $version did not start. The version before is back." >&2
  fi
  exit 1
fi

# Keeps this version and the two before it.
find "$home/releases" -mindepth 1 -maxdepth 1 -type d ! -name "$version" -printf '%T@ %p\n' | sort -rn | tail -n +3 | cut -d' ' -f2- | xargs -r rm -rf
echo "Version $version is running"
