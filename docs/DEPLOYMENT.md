# Deploying TalkBie

How to put the site, the back office, the chat and the API online, and keep them running. Read section 1 first: it
decides where each part can be hosted.

**Deploying the split version to the VPS, step by step with checkboxes: `docs/DEPLOY-STEP-BY-STEP.md`.**

Related guides: `docs/MOVING-DATA.md` (bring your current data), `docs/ENCRYPTION.md` (the chat's encryption key).

---

## 1. Three things to know first

**1. There are two programs: the API and the website** (one repository, `apps/api` and `apps/web`).

| Program | Folder | Port | What it serves |
|---|---|---|---|
| **API** | `apps/api` | 3001 | Database (Payload + MongoDB), chat (`/chat-api/*`), matches (`/match-api/*`), files (`/api/*`), share images (`/brand/*`), the back office `/admin`, Payload's `/cms`, the API docs `/docs` (Swagger), and `/site-api/*` (the data the website shows) |
| **Website** | `apps/web` | 3000 | The public pages (`/en`, `/fr/chat`…). It has **no database**: it reads everything from the API, and passes `/chat-api`, `/match-api`, `/api` and `/brand` on to the API, so browsers only ever see the website's address |

Addresses in production: the site on `https://oddsclub.example`, the API on `https://api.oddsclub.example` (back
office: `https://api.oddsclub.example/admin`, API docs: `/docs`). **The mobile app calls the API address directly.**
Start the API first; the website shows an error page while the API is down.

**2. The API must run as ONE long-running server.**
The live chat (new messages, who is online, typing, ticks) keeps its connections in the server's memory. So:
- run **one API instance** — no auto-scaling to several copies (messages would only reach people connected to the
  same copy). The website holds no state: it can run several copies;
- use a host that keeps the process running: a VPS, Docker, or a platform like Railway, Render, Fly.io or DigitalOcean
  App Platform.

**Not Vercel or other serverless hosting for the API.** There, every request may land on a different short-lived copy
and long connections are cut: the chat would stop being live. **Several API processes are possible with Redis:
`docs/SCALING.md`.** Without `REDIS_URL`, the rule above holds.

**3. Files stay on Cloudflare R2.** Images, wallpapers, stickers, chat pictures and voice messages are stored in your
R2 bucket, not on the server. The server's disk can be thrown away at any time; nothing is lost.

## 2. What you need

| | Notes |
|---|---|
| A server or platform | API: 1 instance, **2 GB RAM minimum** (4 GB if you build on it). Website: ~300 MB. Node **22.23.5 or newer** (or 24 / 26), pnpm 10 |
| MongoDB | A managed database is easiest, e.g. **MongoDB Atlas** (backups and disk encryption included). Same region as the server |
| Cloudflare R2 | The bucket you use today (`R2_*` values from your `.env`) |
| A domain | e.g. `oddsclub.example` **and** `api.oddsclub.example`, both with **HTTPS** (required: sign-in cookies and the microphone need it) |
| Your current data (optional) | A snapshot made with `pnpm data:export` (see section 5) |

## 3. Environment variables

Set these in the platform's settings (or the `.env` files on a VPS). Never commit them.

### API (`apps/api/.env`; template: `apps/api/.env.example`)

| Variable | Required | Value |
|---|---|---|
| `DATABASE_URL` | yes | MongoDB connection string, e.g. `mongodb+srv://user:pass@cluster.mongodb.net/oddsclub` |
| `PAYLOAD_SECRET` | yes | Long random string: `openssl rand -hex 32`. Signs sign-in sessions — changing it later signs everyone out |
| `NEXT_PUBLIC_SERVER_URL` | yes | **The API's** public address, e.g. `https://api.oddsclub.example`, **no trailing slash**. Back office, `/docs`, the address the mobile app uses |
| `SITE_URL` | yes | **The website's** public address, e.g. `https://oddsclub.example`. Invite links, share images, sitemap, links from the back office to the site. Its sign-in cookie is accepted by the API |
| `CHAT_MASTER_KEY` | yes | Encrypts chat texts (`docs/ENCRYPTION.md`). **Same key as the database's data** if you restore a snapshot; else a new one: `node -e "console.log(require('crypto').randomBytes(32).toString('base64'))"`. **Back it up** |
| `R2_ACCOUNT_ID` `R2_BUCKET` `R2_ACCESS_KEY_ID` `R2_SECRET_ACCESS_KEY` | yes | Same as today |
| `R2_PUBLIC_URL` | recommended | The bucket's custom domain (e.g. `https://media.oddsclub.example`) — images then come from Cloudflare's CDN |
| `VAPID_PUBLIC_KEY` `VAPID_PRIVATE_KEY` | recommended | Browser notifications of new chat messages (`docs/NOTIFICATIONS.md`). Copy the **same pair** as in your local `.env` (or make a new one: `pnpm --filter @oddsclub/api exec web-push generate-vapid-keys`). Without them, notifications are simply off. Changing the pair later means everyone has to turn notifications on again |
| `VAPID_SUBJECT` | no | Contact for the push services: `mailto:you@yourdomain` or the site's `https://` address |
| `EXPO_ACCESS_TOKEN` / `FCM_*` / `APNS_*` | no | Phone notifications for the mobile app (`docs/NOTIFICATIONS.md`, "Mobile app") |
| `API_DOCS` | no | `off` hides the Swagger page `/docs` (on by default) |
| `API_PUBLIC_URL` | no | The address `/docs` sends test calls to, if different from `NEXT_PUBLIC_SERVER_URL` |
| `OC_AUTO_SEED` | no | Leave unset: on start the server adds any texts that new code needs. `false` turns that off |
| `NODE_ENV` | — | `production` (platforms and `pnpm start` set it) |

### Website (`apps/web/.env`; template: `apps/web/.env.example`)

| Variable | Required | Value |
|---|---|---|
| `API_URL` | yes | Where the website reaches the API **from the server** — the private address when both run on one machine (`http://127.0.0.1:3001`), else `https://api.oddsclub.example` |
| `SITE_URL` | yes | The website's public address (same as the API's `SITE_URL`) — page links, Open Graph tags |

The website has no secrets: no database, no keys.

### MongoDB Atlas: user, password and `DATABASE_URL`

The database user and password are not separate settings — they are part of `DATABASE_URL`.

1. **Security → Database Access → Add New Database User**: method *Password*, a username (e.g. `oddsclub-app`),
   *Autogenerate Secure Password* (copy it), role *Read and write to any database* (or only the `oddsclub` database).
2. **Security → Network Access → Add IP Address**: the server's public IP. Platforms without a fixed IP: `0.0.0.0/0`
   (any address — the password still protects it). Add your own computer's IP too, to restore the snapshot from it.
3. **Database → your cluster → Connect → Drivers**: copy the connection string.
4. Fill in the user and password and **add the database name before `?`**:
   ```
   DATABASE_URL=mongodb+srv://oddsclub-app:YourPassword@cluster0.abcde.mongodb.net/oddsclub?retryWrites=true&w=majority
   ```
   Without `/oddsclub` the data lands in a database called `test`. Special characters in the password
   (`@ : / ? # [ ] %`) must be URL-encoded (`@` → `%40`) — or generate a password with letters and numbers only.

Where uploads go is chosen in the back office → **Settings → Storage** (docs/STORAGE.md). Without `R2_*` and without a service added there, uploads stay on the API server in `STORAGE_DIR` (default `./uploads`). That folder must then be **backed up** with the database and kept outside the release folder (e.g. `STORAGE_DIR=/var/lib/oddsclub/uploads`), or files are lost on redeploy.

## 4. Choose how to run it

### Option A — a VPS (Ubuntu), the most control

**Our VPS: follow `docs/VPS-SETUP.md`** (scripted: security, two systemd services `oddsclub-api` + `oddsclub-web`,
Nginx + Cloudflare, deploy with rollback). The generic steps below remain for other servers.

```bash
# once: Node 22 + pnpm
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash - && sudo apt-get install -y nodejs
sudo corepack enable && corepack prepare pnpm@10.33.0 --activate

# the code
git clone <your repository> oddsclub && cd oddsclub
cp apps/api/.env.example apps/api/.env && nano apps/api/.env    # section 3, API
cp apps/web/.env.example apps/web/.env && nano apps/web/.env    # section 3, website
pnpm install --frozen-lockfile
pnpm build                                # builds the API, then the website; needs ~4 GB RAM (else build elsewhere or add swap)
```

Keep them running with **pm2** (restarts on crash and on reboot):

```bash
sudo npm i -g pm2
pm2 start "pnpm --filter @oddsclub/api start" --name oddsclub-api   # port 3001
pm2 start "pnpm --filter @oddsclub/web start" --name oddsclub-web   # port 3000
pm2 save && pm2 startup                    # follow the printed command
pm2 logs oddsclub-api                      # logs
```

Put **Nginx** in front for HTTPS (`sudo apt install nginx certbot python3-certbot-nginx`). The ready-made file is
`deploy/vps/nginx-oddsclub.conf`; in short:

```nginx
map $http_upgrade $connection_upgrade { default upgrade; '' ''; }

server {                                          # the website
  server_name oddsclub.example;
  client_max_body_size 12m;                       # photos, voice messages, stickers

  location ^~ /chat-api/stream {                  # the live chat: straight to the API, never buffered
    proxy_pass http://127.0.0.1:3001;
    proxy_http_version 1.1;
    proxy_set_header Connection '';
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_buffering off;
    proxy_cache off;
    proxy_read_timeout 1h;
  }
  location ~ ^/(chat-api|match-api|api|brand)/ {  # API calls: straight to the API (saves a hop)
    proxy_pass http://127.0.0.1:3001;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  }
  location ~ ^/(admin|cms|docs)(/|$) { return 301 https://api.oddsclub.example$request_uri; }
  location / {
    proxy_pass http://127.0.0.1:3000;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  }
}

server {                                          # the API: back office, /docs, mobile app
  server_name api.oddsclub.example;
  client_max_body_size 12m;
  location / {
    proxy_pass http://127.0.0.1:3001;
    proxy_http_version 1.1;
    proxy_set_header Connection '';
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_buffering off;                          # the mobile app's live chat stream
    proxy_read_timeout 1h;
  }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/oddsclub /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d oddsclub.example -d api.oddsclub.example   # free HTTPS certificate, renews itself
```

Without the Nginx shortcuts the website still works: it passes `/chat-api`, `/api`… on to the API itself.

### Option B — Docker

The root `Dockerfile` builds **two images** from one build, chosen with `--target` (configuration is given when the
container starts, never baked in; `.dockerignore` keeps `.env` files, `seed-data/` and `node_modules` out).

```bash
docker build --target api -t oddsclub-api .
docker build --target web -t oddsclub-web .
docker network create oddsclub
docker run -d --name oddsclub-api --network oddsclub --restart unless-stopped -p 3001:3001 --env-file api.env oddsclub-api
docker run -d --name oddsclub-web --network oddsclub --restart unless-stopped -p 3000:3000 \
  -e API_URL=http://oddsclub-api:3001 -e SITE_URL=https://oddsclub.example oddsclub-web
```

`api.env` holds the API variables of section 3. Run **one** API container, behind the same Nginx / HTTPS as option A
(or your platform's proxy). Maintenance commands work inside it: `docker exec -it oddsclub-api pnpm chat:crypto`.
For a local try with a database included: `docker compose up --build` (`docker-compose.yml`: mongo + api + web).

> The images haven't been built on the development machine yet (Docker wasn't running). Build them once before
> relying on them.

### Option C — a platform (Railway, Render, Fly.io, DigitalOcean App Platform)

Create **two services** from the same repository:

| Setting | API service | Website service |
|---|---|---|
| Build command | `pnpm install --frozen-lockfile && pnpm build:api` (or Dockerfile, target `api`) | `pnpm install --frozen-lockfile && pnpm build:web` (or target `web`) |
| Start command | `pnpm --filter @oddsclub/api start` | `pnpm --filter @oddsclub/web start` |
| Port | `3001` (or the platform's `PORT`) | `3000` (or the platform's `PORT`) |
| Instances | **exactly 1**, auto-scaling **off** | any |
| Health check | `/site-api/languages` | `/robots.txt` |
| Domain | `api.oddsclub.example` | `oddsclub.example` |
| Environment | section 3, API | section 3, website (`API_URL` = the API service's private or public address) |

Node version: 22.23.5+ (`engines` in `package.json`). Long open connections are fine on these platforms (the chat sends
a small "ping" every 20 seconds, which keeps them open through proxies). Add your domains in the platform; it provides
HTTPS.

**Small plans (512 MB, e.g. Render free):** start the API with this instead (from `apps/api`):

```bash
NODE_OPTIONS="--no-deprecation --max-old-space-size=256" node ../../node_modules/next/dist/bin/next start
```

Measured (production build, ~100 page views): `pnpm start` = pnpm 98 MB + cross-env 38 MB + Next growing past 495 MB
(≈ 630 MB → the platform kills it: "ELIFECYCLE Command failed" with no error, then "Instance restarted"). Started
directly with the heap capped: **271 MB in total, flat**. Node only frees memory when it thinks memory is short; the cap
tells it. `next start` reads the platform's `PORT` by itself. If the log ever shows "JavaScript heap out of memory",
raise 256 to 320. (Measured before the split; the API alone needs a little less, the website much less.)

## 5. The database: start fresh or bring your data

**Bring your current data (recommended)** — everything, including accounts and chat history:
1. On your computer: `pnpm data:export` (→ `seed-data/snapshot/`).
2. Still on your computer, point `.env`'s `DATABASE_URL` at the **new, empty production database** (keep the same
   `CHAT_MASTER_KEY` and `R2_*`), then run `pnpm seed`. It restores the snapshot.
3. Put `DATABASE_URL` back to your local database.
4. Production must use that **same `CHAT_MASTER_KEY`** (section 3).

Details and troubleshooting: `docs/MOVING-DATA.md`.

**Start fresh** — an empty database: the server fills in the default content (languages, texts, demo partners, chat
rules) on its first start. Then open `https://api.<your domain>/admin`: on an empty database the sign-in page offers to
**create the first team account**.

## 6. After the first deploy — check

- [ ] `https://<domain>/` opens the site in the right language; the partner switcher, pictures and hero images show.
- [ ] `https://api.<domain>/docs` opens the API docs (Swagger); `/site-api/languages` answers.
- [ ] `https://api.<domain>/admin` (or `https://<domain>/admin`, which sends you there) — sign in (or create the first account); open Partners, Translations, Groups & channels.
- [ ] Chat: open it, sign in as a member, send a message, open a second browser — it arrives **live**, ticks change.
- [ ] Send a picture and a voice message (uploads + R2 work; microphone works only on HTTPS).
- [ ] `pnpm chat:crypto` (on the server / in the container) shows `Master key: set` and `0 plain`.
- [ ] Logs show no `CHAT_MASTER_KEY is missing` and no R2 errors.
- [ ] Optional cleanup: delete `src/app/my-route/` (the template's example route, still answering at `/my-route`).
- [ ] Optional: e-mail isn't configured — "forgot password" requests are handled by the team in the back office
      (Password resets); Payload's own e-mails only go to the log.

## 7. Updating to a new version

```bash
git pull
pnpm install --frozen-lockfile
pnpm build
pm2 restart oddsclub-api oddsclub-web   # or rebuild both Docker images / or the platform redeploys both services
```

On start the server adds any new texts automatically (your back-office edits are never overwritten). People connected
to the chat reconnect by themselves after a few seconds.

## 8. Backups

| What | How |
|---|---|
| Database | Atlas: automatic backups (check the plan). Self-hosted: `mongodump --uri "$DATABASE_URL" --out backup-$(date +%F)` daily |
| Everything in one go | `pnpm data:export` (a full snapshot, restorable with `pnpm seed` — `docs/MOVING-DATA.md`) |
| Files | They are on R2 — keep the bucket; optionally enable R2's object versioning / lifecycle rules |
| Secrets | `CHAT_MASTER_KEY`, `PAYLOAD_SECRET`, `R2_*`, `DATABASE_URL` in a password manager. **Without `CHAT_MASTER_KEY` a database backup's chat texts can't be read** |

## 9. Troubleshooting

| Symptom | Likely cause → fix |
|---|---|
| Chat messages appear only after a reload | The proxy buffers the live connection → Nginx `proxy_buffering off` on `/chat-api/stream` (section 4); or several instances are running → set exactly 1 |
| "Connecting…" forever in the chat | The live connection is blocked or cut → check the proxy timeout (≥ 1 h) and that `/chat-api/stream` reaches the app |
| Uploading a photo / voice message fails | Body size limit at the proxy → `client_max_body_size 12m`; videos, documents, encrypted files, stories and chat backups need the 100 MB block of `deploy/vps/nginx-oddsclub.conf` |
| Pictures don't load | `R2_*` / `R2_PUBLIC_URL` wrong, or a different bucket than the data refers to |
| Messages show "🔒 This message can't be read" | `CHAT_MASTER_KEY` missing or not the key the data was encrypted with (`docs/ENCRYPTION.md`) |
| Everyone was signed out | `PAYLOAD_SECRET` changed — expected; passwords are unchanged |
| Invite links / share images point to localhost | The API's `SITE_URL` not set to the website's public `https://` address (then restart — it's read when the server runs, no rebuild needed) |
| WhatsApp / Facebook link preview has no logo | Set `SITE_URL` (both programs), redeploy, then share a **new** link (WhatsApp caches a preview per link for a while — adding `?x=1` gives a fresh one). If the logo still doesn't load, the server log shows a line starting with `[brand]` with the reason |
| Microphone button missing / not working | The site isn't on HTTPS |
| `pnpm build` killed / out of memory | Build on a machine with ≥ 4 GB RAM (add swap on a small VPS), or build the Docker image elsewhere |
| The website shows "API unreachable" / error 500 on every page | The API isn't running or `API_URL` is wrong → start the API first, check `curl $API_URL/site-api/languages` from the website's server |
| Signed in on the website but the API says signed out | The API's `SITE_URL` must be the website's exact address (`https://`, no slash): the API only trusts the sign-in cookie from that address |
| Back office theme preview stays empty | The website must allow being framed by the API address (the Nginx file sets `frame-ancestors 'self' https://api.<domain>`) |
