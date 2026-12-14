#!/usr/bin/env bash
# OddsClub — install what the site needs on the VPS. Run ONCE after harden.sh, as the admin user:
#
#   scp deploy/vps/{setup-server.sh,deploy.sh,oddsclub-api.service,oddsclub-web.service,nginx-oddsclub.conf} oddsclub:/tmp/
#   ssh -t oddsclub sudo bash /tmp/setup-server.sh your-domain.com
#
# Safe to run again (e.g. with a new domain, or to move from the old single service to the API + website pair).
# See docs/VPS-SETUP.md. Two services: oddsclub-api (port 3001, api.<domain>) and oddsclub-web (port 3000, <domain>).
set -euo pipefail

DOMAIN="${1:-}"
REPO="${REPO:-git@github.com:dondivin/nextjs-web.git}"
NODE_MAJOR=22
PNPM_VERSION=10.33.0
BASE=/srv/oddsclub
APP_USER=oddsclub
HERE="$(cd "$(dirname "$0")" && pwd)"

say()  { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31mXX  %s\033[0m\n' "$*"; exit 1; }

[[ $EUID -eq 0 ]] || die "Run with sudo."
[[ -n "$DOMAIN" && "$DOMAIN" != *"/"* && "$DOMAIN" == *.* ]] || die "Usage: sudo bash setup-server.sh your-domain.com"
id "$APP_USER" &>/dev/null || die "User $APP_USER missing: run harden.sh first."
for f in deploy.sh oddsclub-api.service oddsclub-web.service nginx-oddsclub.conf; do [[ -f "$HERE/$f" ]] || die "$f must be next to this script."; done

say "1/6 Node.js $NODE_MAJOR, pnpm $PNPM_VERSION, git, nginx"
export DEBIAN_FRONTEND=noninteractive
if ! node -v 2>/dev/null | grep -q "^v$NODE_MAJOR\."; then
  install -d -m 755 /etc/apt/keyrings
  curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor --yes -o /etc/apt/keyrings/nodesource.gpg
  echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_$NODE_MAJOR.x nodistro main" \
    > /etc/apt/sources.list.d/nodesource.list
  apt-get update -q
fi
apt-get -y -q install nodejs git nginx
npm install -g --no-fund --no-audit "pnpm@$PNPM_VERSION" >/dev/null
echo "node $(node -v) · pnpm $(pnpm -v) · $(nginx -v 2>&1)"

say "2/6 Folders: $BASE/{releases,shared}"
install -d -m 750 -o "$APP_USER" -g "$APP_USER" "$BASE" "$BASE/releases" "$BASE/shared" "$BASE/.ssh"
chmod 700 "$BASE/.ssh"
if [[ ! -f "$BASE/shared/.env" ]]; then
  install -m 600 -o "$APP_USER" -g "$APP_USER" /dev/null "$BASE/shared/.env"
fi
chmod 600 "$BASE/shared/.env"; chown "$APP_USER:$APP_USER" "$BASE/shared/.env"
# the website's settings: where the API is, and its own public address
if [[ ! -s "$BASE/shared/web.env" ]]; then
  printf 'API_URL=http://127.0.0.1:3001\nSITE_URL=https://%s\n' "$DOMAIN" > "$BASE/shared/web.env"
fi
chmod 600 "$BASE/shared/web.env"; chown "$APP_USER:$APP_USER" "$BASE/shared/web.env"

say "3/6 GitHub access key for the server (read-only deploy key)"
if [[ ! -f "$BASE/.ssh/id_ed25519" ]]; then
  sudo -u "$APP_USER" ssh-keygen -q -t ed25519 -N "" -C "oddsclub-server-deploy" -f "$BASE/.ssh/id_ed25519"
fi
sudo -u "$APP_USER" sh -c "ssh-keyscan -t ed25519 github.com > '$BASE/.ssh/known_hosts' 2>/dev/null"
echo "$REPO" > "$BASE/shared/repo"; chown "$APP_USER:$APP_USER" "$BASE/shared/repo"

say "4/6 Services (systemd) and deploy command"
install -m 644 "$HERE/oddsclub-api.service" /etc/systemd/system/oddsclub-api.service
install -m 644 "$HERE/oddsclub-web.service" /etc/systemd/system/oddsclub-web.service
install -m 755 "$HERE/deploy.sh" /usr/local/sbin/oddsclub-deploy
if [[ "$HERE" != /usr/local/share/oddsclub ]]; then   # kept for re-runs: sudo bash /usr/local/share/oddsclub/setup-server.sh DOMAIN
  install -d -m 755 /usr/local/share/oddsclub
  install -m 644 "$HERE"/{setup-server.sh,deploy.sh,oddsclub-api.service,oddsclub-web.service,nginx-oddsclub.conf} /usr/local/share/oddsclub/
fi
systemctl daemon-reload
systemctl enable oddsclub-api oddsclub-web >/dev/null   # start once the first release exists
# (the old single service, if this server had it, is stopped by the next oddsclub-deploy: no downtime before that)

say "5/6 Nginx for $DOMAIN"
install -d -m 755 /etc/ssl/oddsclub
CF4=$(curl -fsS --max-time 15 https://www.cloudflare.com/ips-v4) || die "Could not fetch Cloudflare's IP list."
CF6=$(curl -fsS --max-time 15 https://www.cloudflare.com/ips-v6) || die "Could not fetch Cloudflare's IP list."
{
  echo "# Real visitor IP from Cloudflare (only trusted from Cloudflare's addresses). Written by setup-server.sh"
  for net in $CF4 $CF6; do echo "set_real_ip_from $net;"; done
  echo "real_ip_header CF-Connecting-IP;"
} > /etc/nginx/conf.d/cloudflare-realip.conf
printf 'server_tokens off;\n' > /etc/nginx/conf.d/hardening.conf
sed "s/__DOMAIN__/$DOMAIN/g" "$HERE/nginx-oddsclub.conf" > /etc/nginx/sites-available/oddsclub
ln -sfn /etc/nginx/sites-available/oddsclub /etc/nginx/sites-enabled/oddsclub
rm -f /etc/nginx/sites-enabled/default
if systemctl is-active --quiet oddsclub 2>/dev/null; then
  # the old single service still runs (moving to API + website): the new routing would send the API's paths to a port
  # nobody listens on yet, so it is switched on by the next oddsclub-deploy, once both new services answer
  echo "nginx: new config written; it goes live with the next 'sudo oddsclub-deploy' (the site stays as it is until then)"
elif [[ -s /etc/ssl/oddsclub/origin.pem && -s /etc/ssl/oddsclub/origin.key ]]; then
  nginx -t && systemctl reload nginx && echo "nginx: running with the Cloudflare origin certificate"
else
  echo "nginx: waiting for the Cloudflare origin certificate (docs/VPS-SETUP.md step F), then: sudo nginx -t && sudo systemctl reload nginx"
fi

say "6/6 Done. Next:"
cat <<EOF
1. Add this key on GitHub → repository → Settings → Deploy keys → Add (read-only, leave "Allow write access" OFF):

$(cat "$BASE/.ssh/id_ed25519.pub")

2. Fill the settings:   sudo -u $APP_USER nano $BASE/shared/.env       (the API: database, keys…)
                        sudo -u $APP_USER nano $BASE/shared/web.env   (the website: API_URL, SITE_URL — already filled)
   In .env:  NEXT_PUBLIC_SERVER_URL=https://api.$DOMAIN   and   SITE_URL=https://$DOMAIN
3. DNS:                 an "api" record (proxied, like the main one) → this server
4. Certificate:         /etc/ssl/oddsclub/origin.pem and origin.key, covering $DOMAIN and *.$DOMAIN (docs/VPS-SETUP.md step F)
5. Deploy:              sudo oddsclub-deploy main
EOF
