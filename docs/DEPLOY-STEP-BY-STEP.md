# Deploying the API and the website — step by step

This takes the new version (API and website as two programs) from your Mac to the VPS. Do the parts in order and tick
each box. Part 1 runs on your Mac; parts 2 to 6 on the server, Cloudflare and the browser.

Domain: **`avitburundi.com`** (server `77.216.176.98`). The commands below are ready to copy.

**Which parts you need:**

| Your server | Do |
|---|---|
| Already runs OddsClub (the old single service `oddsclub`) | Parts 1 → 2 → 3 → 4 → 5 → 6 |
| A brand-new server | Part 1, then Appendix A, then parts 5 → 6 |

**How long:** about 45 minutes the first time. The build on the server takes 3–6 minutes, and the old site stays
online until the new one answers.

---

## What changes when you deploy

Before, the server ran **one** program (`oddsclub`) that did everything. Now it runs **two**:

```
visitor ─HTTPS─> Cloudflare ─> VPS: Nginx ─┬─> avitburundi.com      → website  (oddsclub-web, port 3000)
                                           └─> api.avitburundi.com  → API      (oddsclub-api, port 3001) ─> MongoDB Atlas / R2
```

| Address | What it is |
|---|---|
| `https://avitburundi.com` | The public website (pages, chat in the browser) |
| `https://api.avitburundi.com` | The API: chat, matches, files, the mobile app |
| `https://api.avitburundi.com/admin` | The back office (moved here; `avitburundi.com/admin` redirects to it) |
| `https://api.avitburundi.com/docs` | The API documentation (Swagger) |

Things to know before you start:

- **The database stays the same.** No data is moved or converted. The new fields (edited messages, pinned and archived
  chats) are added as they are used.
- **The team signs in to the back office again**, once: it now lives on `api.avitburundi.com`, a new address for the
  browser.
- **Members stay signed in** on the website. In the chat nothing changes for them.
- **If anything fails, the previous version comes back by itself** (part 6 shows how to do it by hand).

---

## Part 1 — Prepare the code (Mac)

The server downloads the code from GitHub. Everything you deploy must be committed and pushed.

> **Done 2026-12-14:** part 2 (`setup-server.sh avitburundi.com`) ran. Both services are installed, and the new Nginx
> configuration goes live with the next deploy.

### 1.1 Update the lockfile ⚠️ required

`pnpm-lock.yaml` still describes the old single program. The server installs with `--frozen-lockfile`, so without this
step the deploy stops at "2/5 Packages".

In Terminal, in the project folder:

```bash
cd ~/Documents/divin/new/prod/oddsclub
pnpm install
```

It ends without a red `ERR_PNPM…`. Check that it is now current:

```bash
pnpm install --frozen-lockfile --lockfile-only
```

- [ ] This ends without `ERR_PNPM_OUTDATED_LOCKFILE`.

### 1.2 Check that it builds

```bash
pnpm typecheck
pnpm build
```

- [ ] `pnpm typecheck` shows no errors.
- [ ] `pnpm build` ends with the two lists of routes, the API's and then the website's, and no `Failed to compile`.

(This was checked on 2026-12-14: both programs built. Run it again after 1.1.)

### 1.3 Make sure no secrets go to GitHub

```bash
git status --short | grep -E "\.env|\.pem|\.key|seed-data" || echo "nothing secret"
```

- [ ] It prints `nothing secret`. Lines starting with ` D` are deletions of old files, which is fine. If a real `.env`
      shows with `??` or `A`, stop and ask.

`.env`, `apps/api/.env`, `apps/web/.env` and `seed-data/` are in `.gitignore`.

### 1.4 Commit and push

You are on the branch `split-api`.

```bash
git add -A
git status --short | head -40      # look through it: code, docs, deploy/, apps/ — no .env
git commit -m "Split into API + website; mobile app foundations and screens"
git push -u origin split-api
```

- [ ] `git push` ends with `split-api -> split-api` (or `* [new branch]`).

**Which branch will the server deploy?**

- **Simplest:** deploy `split-api` as it is (part 5: `sudo oddsclub-deploy split-api`).
- **Or** merge it into `main` first (GitHub → Pull requests → New → base `main` ← compare `split-api` → Create → Merge),
  then deploy `main`.

---

## Part 2 — Copy the new server files (Mac)

The split brought new service files and a new Nginx configuration. Copy them to the server and run the setup script once
more. It is safe to run again, and **it does not touch the running site**.

```bash
cd ~/Documents/divin/new/prod/oddsclub
scp deploy/vps/setup-server.sh deploy/vps/deploy.sh deploy/vps/oddsclub-api.service deploy/vps/oddsclub-web.service deploy/vps/nginx-oddsclub.conf oddsclub:/tmp/
ssh -t oddsclub sudo bash /tmp/setup-server.sh avitburundi.com
```

It asks for the **`deploy` user's sudo password**. It runs six steps and ends with `6/6 Done. Next:`.

- [ ] It ended with `6/6 Done`.
- [ ] Step 4/6 installed `oddsclub-api` and `oddsclub-web`.
- [ ] Step 5/6 says either `new config written; it goes live with the next 'sudo oddsclub-deploy'`, or that Nginx is
      running with the certificate.

> `ssh oddsclub` is the shortcut set up in `docs/VPS-SETUP.md` step D. If it says
> `Could not resolve hostname oddsclub`, use `ssh -i ~/.ssh/oddsclub_vps deploy@SERVER_IP` instead (and
> `deploy@SERVER_IP:/tmp/` in `scp`).

---

## Part 3 — Cloudflare: the `api.` address (browser)

### 3.1 The DNS record

Cloudflare dashboard → your domain → **DNS → Records → Add record**:

| Type | Name | Target | Proxy |
|---|---|---|---|
| `CNAME` | `api` | `avitburundi.com` | **Proxied** (orange cloud) |

- [ ] The record `api` is listed, with the orange cloud.

### 3.2 The certificate covers `api.`

On the server:

```bash
ssh oddsclub
sudo openssl x509 -in /etc/ssl/oddsclub/origin.pem -noout -ext subjectAltName
```

- **It shows `*.avitburundi.com`:** fine, go to part 4.
- **It shows only `avitburundi.com` (and `www`):** make a new certificate.
  1. Cloudflare → **SSL/TLS → Origin Server → Create Certificate**: RSA, hostnames `avitburundi.com` and
     `*.avitburundi.com`, 15 years → **Create**. Keep the page open.
  2. On the server, replace both files:
     ```bash
     sudo nano /etc/ssl/oddsclub/origin.pem    # delete everything, paste "Origin Certificate", Ctrl+O Enter Ctrl+X
     sudo nano /etc/ssl/oddsclub/origin.key    # delete everything, paste "Private key", same
     sudo chmod 600 /etc/ssl/oddsclub/origin.key
     sudo nginx -t && sudo systemctl reload nginx
     ```
- [ ] The certificate lists `*.avitburundi.com`, and `nginx -t` says `test is successful`.

---

## Part 4 — The settings (server)

### 4.1 The API's settings: `/srv/oddsclub/shared/.env`

```bash
ssh oddsclub
sudo -u oddsclub nano /srv/oddsclub/shared/.env
```

**Change** (or add) these two lines:

```bash
NEXT_PUBLIC_SERVER_URL=https://api.avitburundi.com
SITE_URL=https://avitburundi.com
```

- `NEXT_PUBLIC_SERVER_URL` was `https://avitburundi.com` before. It must now be the **api** address.
- No `/` at the end of either.

**Leave everything else as it is**, in particular:

| Setting | Why it must not change |
|---|---|
| `DATABASE_URL` | the same database: your data stays |
| `PAYLOAD_SECRET` | changing it signs everyone out |
| `CHAT_MASTER_KEY` | **changing it makes every chat message unreadable** |
| `R2_*` | your files |
| `VAPID_*` | changing them turns off everyone's notifications |

Save: Ctrl+O, Enter, Ctrl+X.

- [ ] `NEXT_PUBLIC_SERVER_URL=https://api.avitburundi.com`
- [ ] `SITE_URL=https://avitburundi.com`
- [ ] `CHAT_MASTER_KEY` is unchanged (compare with your password manager).

### 4.2 The website's settings: `/srv/oddsclub/shared/web.env`

Part 2 wrote this file. Check it:

```bash
sudo cat /srv/oddsclub/shared/web.env
```

It must show exactly:

```
API_URL=http://127.0.0.1:3001
SITE_URL=https://avitburundi.com
```

If `SITE_URL` is wrong: `sudo -u oddsclub nano /srv/oddsclub/shared/web.env`, fix it, then save.

- [ ] `web.env` is right.

---

## Part 5 — Deploy (server)

```bash
ssh oddsclub
sudo oddsclub-deploy split-api        # or:  sudo oddsclub-deploy main   (if you merged it in part 1)
```

What you'll see, and what each step does:

| Step | What happens | Time |
|---|---|---|
| `1/5 Code: split-api` | downloads the branch from GitHub; prints `commit <id> <message>` (check it's yours) | seconds |
| `2/5 Packages` | installs the packages | 1–2 min |
| `3/5 Build` | builds the API, then the website. **The old site is still online** | 3–6 min |
| `4/5 Switching` | stops the old `oddsclub` service, starts `oddsclub-api` and `oddsclub-web`, checks both answer, reloads Nginx | ~30 s |
| `5/5 Keeping…` | deletes releases older than the last 3 | seconds |

It ends with `online: <date-time>` and `Done.`

- [ ] `online: …` and `Done.`

If it stops with a red `XX`, see part 6. The site is untouched, or back on the previous version.

---

## Part 6 — Check it works

### 6.1 From the server

```bash
systemctl status oddsclub-api oddsclub-web --no-pager | grep -E "●|Active"
systemctl is-enabled oddsclub 2>/dev/null || echo "old service: gone"
curl -s -o /dev/null -w "api %{http_code}\n" http://127.0.0.1:3001/site-api/languages
curl -s -o /dev/null -w "web %{http_code}\n" http://127.0.0.1:3000/robots.txt
```

- [ ] Both services show `active (running)`.
- [ ] The old service shows `disabled` or `old service: gone`.
- [ ] `api 200` and `web 200`.

### 6.2 In the browser

- [ ] `https://avitburundi.com` opens the site.
- [ ] `https://api.avitburundi.com/docs` opens the API documentation.
- [ ] `https://api.avitburundi.com/chat-api/config` shows text starting with `{"ok":true`.
- [ ] `https://avitburundi.com/admin` sends you to `https://api.avitburundi.com/admin`. Sign in there (team accounts
      sign in once again).
- [ ] Back office → Partners, Translations, Groups: your data is there.
- [ ] Chat: two browsers, signed in as two members. A message arrives **live**, without reloading.
- [ ] Send a picture in the chat: it shows (R2 still works).

### 6.3 The logs (a minute after the deploy)

```bash
sudo journalctl -u oddsclub-api -n 50 --no-pager
sudo journalctl -u oddsclub-web -n 50 --no-pager
```

- [ ] No red errors. Lines like `[seed] translations: N created` are normal: new screen texts being added.

---

## If something goes wrong

### Go back to the previous version (one command)

```bash
ssh oddsclub
sudo oddsclub-deploy --rollback
```

This restarts the version from before this deploy, including the **old single service** if that was the previous one.
Your settings and the database are untouched.

### What the messages mean

| Message | Cause | Fix |
|---|---|---|
| `ERR_PNPM_OUTDATED_LOCKFILE` at 2/5 | Part 1.1 was skipped | Do 1.1 on the Mac, commit, push, deploy again |
| `Remote branch split-api not found` at 1/5 | Not pushed | Part 1.4 (`git push -u origin split-api`) |
| `Permission denied (publickey)` at 1/5 | The server's GitHub key is missing | `docs/VPS-SETUP.md` step E (Deploy keys) |
| `Build failed; the site was not touched.` | A build error, shown above the message | Run `pnpm build` on the Mac. Fix the error, push, deploy again |
| `JavaScript heap out of memory` during build | Not enough memory | `free -h`. The server has 4 GB of swap; check it: `swapon --show` |
| `The new version didn't start; the previous one is back online.` | Usually a wrong `.env` value | Read the log it prints. Check part 4, then deploy again |
| Cloudflare **502** on `api.avitburundi.com` | The API isn't running | `sudo journalctl -u oddsclub-api -n 100 --no-pager` |
| Cloudflare **525 / 526** on `api.` | The certificate doesn't cover `api.` | Part 3.2 |
| `api.avitburundi.com` doesn't open at all | No DNS record | Part 3.1 (can take a few minutes) |
| Log: `MongoServerSelectionError` | Atlas doesn't let the server in | Atlas → Network Access must list the server's IP |
| Chat messages only show after a reload | Something caches the live stream | Cloudflare: no "Cache Everything" rule on `/chat-api/stream` |
| Old chat messages show as gibberish or are missing | `CHAT_MASTER_KEY` changed | Put back the old key (password manager), then `sudo systemctl restart oddsclub-api` |

### Useful commands

| Want to | Command (after `ssh oddsclub`) |
|---|---|
| Watch the API's log live | `sudo journalctl -u oddsclub-api -f` (Ctrl+C to stop) |
| Watch the website's log live | `sudo journalctl -u oddsclub-web -f` |
| Restart both | `sudo systemctl restart oddsclub-api oddsclub-web` |
| Which version is online | `readlink /srv/oddsclub/current` |
| Change a setting | `sudo -u oddsclub nano /srv/oddsclub/shared/.env`, then restart |

---

## After this: the next deploys

From now on, each new version is two steps.

1. **Mac:**
   ```bash
   git add -A && git commit -m "what changed" && git push
   ```
   If you added or removed a package, run `pnpm install` first and commit `pnpm-lock.yaml` with it.
2. **Server:**
   ```bash
   ssh oddsclub
   sudo oddsclub-deploy split-api     # (or main)
   ```

Parts 2 to 4 aren't needed again, unless the files in `deploy/vps/` change.

**The mobile app** points at the API: build it with `--dart-define=OC_API_BASE=https://api.avitburundi.com`
(`apps/mobile/README.md`).

---

## Appendix A — A brand-new server

If the server has never run OddsClub, do these steps from `docs/VPS-SETUP.md` instead of parts 2 to 4, then come back
to part 5. Each has the exact commands there.

| Step in VPS-SETUP | What it does | Where |
|---|---|---|
| B, C | First login; log in with your SSH key | Mac |
| D | `harden.sh`: firewall, no passwords over SSH, the `deploy` user, swap | Mac → server |
| E | `setup-server.sh avitburundi.com`, then add the printed key to GitHub → Settings → Deploy keys (read-only) | Mac → server, GitHub |
| F | Cloudflare: records `@`, `www`, **`api`**; SSL Full (strict); origin certificate for `avitburundi.com` **and** `*.avitburundi.com` | Cloudflare, server |
| G | MongoDB Atlas: the server's IP in Network Access; a database user; the connection string | Atlas |
| H | `/srv/oddsclub/shared/.env`: every setting (`DATABASE_URL`, a new `PAYLOAD_SECRET`, `NEXT_PUBLIC_SERVER_URL=https://api.avitburundi.com`, `SITE_URL`, `CHAT_MASTER_KEY`, `R2_*`, `VAPID_*`, `API_FOOTBALL_KEY`) | server |
| I | Your data: bring it (`pnpm data:export`, then `pnpm seed` against the new database), or start empty | Mac |

Then part 5 (deploy) and part 6 (check), and VPS-SETUP step L (snapshot, backups, uptime monitor).
