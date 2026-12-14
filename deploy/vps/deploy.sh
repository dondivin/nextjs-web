#!/usr/bin/env bash
# OddsClub — put a new version online. Installed as /usr/local/sbin/oddsclub-deploy by setup-server.sh.
#
#   sudo oddsclub-deploy            # newest commit of main
#   sudo oddsclub-deploy staging    # another branch
#   sudo oddsclub-deploy --rollback # back to the previous version
#
# Each version is built in its own folder (releases/<time>); the running site keeps serving until the build is done,
# then "current" is switched and both services restarted (oddsclub-api, then oddsclub-web). If the new version doesn't
# answer within 90 s, the previous one is put back automatically. The last 3 versions are kept.
# Settings: $BASE/shared/.env → apps/api/.env, $BASE/shared/web.env → apps/web/.env (linked into each release).
set -euo pipefail

BASE=/srv/oddsclub
APP_USER=oddsclub
KEEP=3
API_PORT=3001
WEB_PORT=3000

say()  { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31mXX  %s\033[0m\n' "$*"; exit 1; }
as_app() { sudo -u "$APP_USER" -H "$@"; }

[[ $EUID -eq 0 ]] || die "Run with sudo."
exec 9>/run/oddsclub-deploy.lock
flock -n 9 || die "Another deploy is running."

# both answer: the API (its site data) and the website (a page drawn from the API)
healthy() {
  for _ in $(seq 1 45); do
    curl -fsS -o /dev/null --max-time 5 "http://127.0.0.1:$API_PORT/site-api/languages" \
      && curl -fsS -o /dev/null --max-time 10 "http://127.0.0.1:$WEB_PORT/robots.txt" && return 0
    sleep 2
  done
  return 1
}
switch_to() {
  ln -sfn "$1" "$BASE/current.tmp" && mv -T "$BASE/current.tmp" "$BASE/current"
  chown -h "$APP_USER:$APP_USER" "$BASE/current"
  # moving from the old single service (before the API / website split): it held port 3000
  if systemctl list-unit-files oddsclub.service &>/dev/null && systemctl is-enabled oddsclub &>/dev/null; then
    systemctl disable --now oddsclub || true
  fi
  if [[ -f "$1/apps/api/package.json" ]]; then
    systemctl restart oddsclub-api && systemctl restart oddsclub-web
  else
    # a version from before the split (rollback): the old single service
    systemctl stop oddsclub-web oddsclub-api 2>/dev/null || true
    systemctl start oddsclub
  fi
}

PREV="$(readlink -f "$BASE/current" 2>/dev/null || true)"

if [[ "${1:-}" == "--rollback" ]]; then
  TARGET=$(ls -1d "$BASE"/releases/*/ 2>/dev/null | sed 's#/$##' | grep -vx "$PREV" | sort | tail -1 || true)
  [[ -n "$TARGET" ]] || die "No previous version to go back to."
  say "Going back to $(basename "$TARGET")"
  switch_to "$TARGET"
  healthy && { echo "OK"; exit 0; } || die "The previous version doesn't answer either: journalctl -u oddsclub-api -u oddsclub-web -n 100"
fi

BRANCH="${1:-main}"
REPO="$(cat "$BASE/shared/repo")"
[[ -s "$BASE/shared/.env" ]] || die "$BASE/shared/.env is empty: fill it first."
[[ -s "$BASE/shared/web.env" ]] || die "$BASE/shared/web.env is missing: run setup-server.sh again (it writes it)."
REL="$BASE/releases/$(date -u +%Y%m%d-%H%M%S)"

say "1/5 Code: $BRANCH"
as_app git clone -q --depth 1 --branch "$BRANCH" "$REPO" "$REL"
as_app ln -s "$BASE/shared/.env" "$REL/apps/api/.env"
as_app ln -s "$BASE/shared/web.env" "$REL/apps/web/.env"
echo "commit $(as_app git -C "$REL" log -1 --format='%h %s')"

say "2/5 Packages"
cd "$REL"
as_app pnpm install --frozen-lockfile --prefer-offline

say "3/5 Build (a few minutes; the site stays online)"
if ! as_app env NODE_ENV=production pnpm build; then
  rm -rf "$REL"; die "Build failed; the site was not touched."
fi

say "4/5 Switching to the new version"
switch_to "$REL"
if ! healthy; then
  journalctl -u oddsclub-api -u oddsclub-web -n 40 --no-pager || true
  if [[ -n "$PREV" && -d "$PREV" ]]; then
    switch_to "$PREV"
    die "The new version didn't start; the previous one is back online. Log above."
  fi
  die "The site didn't start. Log above (and: journalctl -u oddsclub-api -u oddsclub-web -f)."
fi
# (re)load nginx's routing: needed once when moving from the single service to API + website, harmless after
nginx -t -q 2>/dev/null && systemctl reload nginx || echo "warning: nginx config not reloaded (sudo nginx -t shows why)"
echo "online: $(basename "$REL")"

say "5/5 Keeping the last $KEEP versions"
ls -1d "$BASE"/releases/*/ | sed 's#/$##' | sort | head -n -"$KEEP" | while read -r old; do
  [[ "$old" == "$(readlink -f "$BASE/current")" ]] || rm -rf "$old"
done
echo "Done."
