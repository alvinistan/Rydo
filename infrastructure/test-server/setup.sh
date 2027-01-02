#!/usr/bin/env bash
# Prepares the test server (Ubuntu 24.04). Runs as root before each installation, and changes only what is missing.
# Reads /etc/marketplace/server with DOMAIN, EMAIL and TESTERS, which aws.yaml writes.
set -euo pipefail
umask 022

here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null
. /etc/marketplace/server
: "${DOMAIN:?}" "${EMAIL:?}" "${TESTERS:?}"

echo "== Programs"
packages=(openjdk-21-jre-headless postgresql-16 postgresql-16-postgis-3 redis-server nginx-light certbot python3-certbot-dns-route53
  wireguard-tools qrencode ufw unattended-upgrades git curl)
if ! dpkg -s "${packages[@]}" > /dev/null 2>&1; then
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${packages[@]}" > /dev/null
fi

# For work on the server itself. The websites are built by GitHub and need no Node.js here.
snap list node > /dev/null 2>&1 || snap install node --classic --channel=22/stable > /dev/null

echo "== Memory"
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile.new
  chmod 600 /swapfile.new
  mkswap /swapfile.new > /dev/null
  mv /swapfile.new /swapfile
  echo "/swapfile none swap sw 0 0" >> /etc/fstab
fi
grep -q '^/swapfile ' /proc/swaps || swapon /swapfile

echo "== Private connection"
if [ ! -f /etc/wireguard/wg0.conf ]; then
  (umask 077; printf '[Interface]\nAddress = 10.8.0.1/24\nListenPort = 51820\nPrivateKey = %s\n' "$(wg genkey)" > /etc/wireguard/wg0.conf)
fi
systemctl enable --now wg-quick@wg0
# Strangers reach only WireGuard, people with a key only the websites. The server passes nothing on to other places.
ufw default deny incoming > /dev/null
ufw allow 51820/udp > /dev/null
ufw allow in on wg0 to any port 443 proto tcp > /dev/null
ufw allow in on wg0 to any port 22 proto tcp > /dev/null
ufw --force enable > /dev/null
# SSH only inside the private connection, only with a key, and never as root. "marketplace-test add-ssh-key" adds a key.
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\nAllowUsers ubuntu\n' > /etc/ssh/sshd_config.d/10-marketplace.conf
install -d -m 0755 /run/sshd
sshd -t
systemctl try-reload-or-restart ssh

echo "== Folders"
id marketplace > /dev/null 2>&1 || useradd --system --home-dir /var/lib/marketplace --shell /usr/sbin/nologin marketplace
install -d -m 755 /opt/marketplace /opt/marketplace/releases /var/lib/marketplace
install -d -m 700 -o marketplace -g marketplace /var/lib/marketplace/files /var/lib/marketplace/backups
# The web server reads the page with the login codes here.
install -d -m 750 -o marketplace -g www-data /var/lib/marketplace/codes

echo "== Database"
systemctl enable --now postgresql redis-server
in_database() { runuser -u postgres -- psql -qtAv ON_ERROR_STOP=1 "$@"; }
if [ ! -f /etc/marketplace/secrets ]; then
  (
    umask 077
    printf 'DATABASE_PASSWORD=%s\nTOKEN_SECRET=%s\nDATA_KEY=%s\n' "$(openssl rand -hex 24)" "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" \
      > /etc/marketplace/secrets.new
    printf 'FIRST_ADMIN_EMAIL=%s\nFIRST_ADMIN_PASSWORD=%s\n' "$EMAIL" "$(openssl rand -hex 12)" > /etc/marketplace/first-admin
    mv /etc/marketplace/secrets.new /etc/marketplace/secrets
  )
fi
# shellcheck source=/dev/null
. /etc/marketplace/secrets
[ -n "$(in_database -c "SELECT 1 FROM pg_roles WHERE rolname = 'marketplace'")" ] || in_database -c "CREATE ROLE marketplace LOGIN"
# Through the standard input, so that the password is not in the list of running programs.
echo "ALTER ROLE marketplace PASSWORD '$DATABASE_PASSWORD'" | in_database
[ -n "$(in_database -c "SELECT 1 FROM pg_database WHERE datname = 'marketplace'")" ] || runuser -u postgres -- createdb -O marketplace marketplace
for extension in postgis btree_gist pg_trgm; do
  in_database marketplace -c "SET client_min_messages = warning" -c "CREATE EXTENSION IF NOT EXISTS $extension"
done

echo "== Settings"
# staging: the server refuses unsafe settings, but allows test payments. Production refuses those.
cat > /etc/marketplace/settings <<SETTINGS
APP_ENV=staging
SERVER_ADDRESS=127.0.0.1
DATABASE_URL=jdbc:postgresql://localhost:5432/marketplace
DATABASE_USER=marketplace
REDIS_URL=redis://localhost:6379
FILES_DIRECTORY=/var/lib/marketplace/files
WEBSITE_URL=https://app.$DOMAIN
ALLOWED_ORIGINS=https://app.$DOMAIN,https://company.$DOMAIN,https://admin.$DOMAIN
PAYMENT_PROVIDER=sandbox
TRANSFERS_ENABLED=true
SMS_PROVIDER=testers
SMS_FILE=/var/lib/marketplace/codes/index.html
SETTINGS
[ -f /etc/marketplace/testers ] || (umask 077; echo "TESTER_PHONES=$TESTERS" > /etc/marketplace/testers)
install -m 644 "$here/marketplace.service" "$here/marketplace-backup.service" "$here/marketplace-backup.timer" \
  "$here/marketplace-watch.service" "$here/marketplace-watch.timer" /etc/systemd/system/
install -m 755 "$here/marketplace-test" /usr/local/sbin/marketplace-test
install -m 755 "$here/backup.sh" /opt/marketplace/backup.sh
systemctl daemon-reload
systemctl enable marketplace > /dev/null
systemctl enable --now marketplace-backup.timer marketplace-watch.timer

echo "== Certificate and web server"
if [ ! -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]; then
  certbot certonly --dns-route53 --non-interactive --agree-tos --email "$EMAIL" --cert-name "$DOMAIN" -d "*.$DOMAIN" \
    --deploy-hook "systemctl reload nginx" > /dev/null
fi
sed "s/DOMAIN/$DOMAIN/g" "$here/nginx.conf" > /etc/nginx/sites-available/marketplace
ln -sfn /etc/nginx/sites-available/marketplace /etc/nginx/sites-enabled/marketplace
rm -f /etc/nginx/sites-enabled/default
nginx -qt
systemctl enable nginx > /dev/null
systemctl reload-or-restart nginx
echo "The server is ready"
