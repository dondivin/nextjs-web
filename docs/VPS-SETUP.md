# VPS setup, A to Z

Putting OddsClub online on the Cloud VPS 4 (Ubuntu 24.04), domain on Cloudflare, database on MongoDB Atlas, files on
Cloudflare R2. Do the steps in order. Commands marked **Mac** run in Terminal on your computer; **server** runs on the VPS.

Files used: `deploy/vps/` (`harden.sh`, `setup-server.sh`, `deploy.sh`, `oddsclub-api.service`, `oddsclub-web.service`, `nginx-oddsclub.conf`).
Why each security setting exists: `docs/VPS-SECURITY.md`.

Write these down as you go (in your password manager, never in a chat): server IP, root password, `deploy` sudo
password, the `.env` values.

```
visitor ─HTTPS─> Cloudflare ─HTTPS─> VPS: Nginx :443 ─┬─> website 127.0.0.1:3000 (oddsclub-web) ──┐
                                                      └─> API     127.0.0.1:3001 (oddsclub-api) <─┘ ─> MongoDB Atlas / R2
(your-domain.com → website; its /chat-api, /api… and api.your-domain.com → API; user oddsclub for both)
you ─SSH key─> VPS :22 (user deploy)
```

---

## A. Before you start (Mac)

1. The code that goes online must be **committed and pushed** to GitHub. The server downloads it from there
   (`github.com/dondivin/nextjs-web`, branch `main` by default; another branch works too: step J).
2. The repository is **public** right now: anyone can read the code. No passwords are in it (checked), but making it
   **private** is better: GitHub → repository → Settings → General → Danger zone → Change visibility. The server uses its
   own read-only key (step E), so it works either way.
3. The SSH key for the server already exists on your Mac: `~/.ssh/oddsclub_vps` (private, never share) and
   `~/.ssh/oddsclub_vps.pub` (public, safe to paste anywhere).

## B. First login (Mac)

In the provider's panel find the server's **IPv4 address** (not the VNC address with a port like `:63028`).

```bash
ssh root@SERVER_IP
```

First time it asks `Are you sure you want to continue connecting?` → `yes`. Then the root password from the panel
(typing shows nothing; that's normal). You're in when the prompt ends with `root@...:~#`. Type `exit` to leave.

| Message | Meaning |
|---|---|
| `Could not resolve hostname …:63028` | A port was written with `:`. SSH uses `-p 63028`, but normally there's no port at all |
| `Connection timed out` / `refused` | Wrong IP, or the server is still installing (panel → status) |
| `Permission denied` | Wrong password (copy it from the panel; or reset it there) |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Server reinstalled on the same IP: `ssh-keygen -R SERVER_IP`, try again |

## C. Log in with the key instead of the password (Mac)

```bash
ssh-copy-id -i ~/.ssh/oddsclub_vps.pub root@SERVER_IP     # root password one last time
ssh -i ~/.ssh/oddsclub_vps root@SERVER_IP                  # must NOT ask for a password now
```

## D. Lock the server down (Mac → server)

From the project folder on your Mac:

```bash
scp -i ~/.ssh/oddsclub_vps deploy/vps/harden.sh root@SERVER_IP:/root/
ssh -t -i ~/.ssh/oddsclub_vps root@SERVER_IP bash /root/harden.sh
```

Takes 2–5 minutes. It asks once for the **sudo password of the new user `deploy`**: choose a long one, save it.
After this: no root login, no passwords over SSH, firewall on, automatic security updates (details:
`docs/VPS-SECURITY.md`).

**Keep that window open.** In a **new** Terminal window, add this to `~/.ssh/config` on your Mac (`nano ~/.ssh/config`):

```
Host oddsclub
  HostName SERVER_IP
  User deploy
  IdentityFile ~/.ssh/oddsclub_vps
  IdentitiesOnly yes
```

Then:

```bash
ssh oddsclub          # logs in as deploy, no password
sudo -v               # asks the deploy sudo password → works
exit
```

Works? Close the old window. If the script ended with "A reboot is needed": `ssh oddsclub`, `sudo reboot`, wait 1 minute.
Locked out? Provider panel → VNC console → log in as root with the root password.

## E. Install Node, Nginx and the site's service (Mac → server)

Replace `your-domain.com` with the real domain (without `https://` and without `www`).

```bash
scp deploy/vps/setup-server.sh deploy/vps/deploy.sh deploy/vps/oddsclub-api.service deploy/vps/oddsclub-web.service deploy/vps/nginx-oddsclub.conf oddsclub:/tmp/
ssh -t oddsclub sudo bash /tmp/setup-server.sh your-domain.com
```

It installs Node 22, pnpm, git and Nginx, creates the folders, the two services (`oddsclub-api`, `oddsclub-web`) and the `oddsclub-deploy` command, and at the
end **prints a key** starting with `ssh-ed25519 … oddsclub-server-deploy`.

Give that key read access to the code: GitHub → `nextjs-web` → **Settings → Deploy keys → Add deploy key**, title
`VPS`, paste the key, **leave "Allow write access" off** → Add key.

## F. Cloudflare (browser)

In the Cloudflare dashboard of your domain:

1. **DNS → Records**:
   - `A`, name `@`, IPv4 = SERVER_IP, **Proxied** (orange cloud).
   - `CNAME`, name `www`, target `your-domain.com`, Proxied.
   - `CNAME`, name `api`, target `your-domain.com`, Proxied (the API: back office, `/docs`, the mobile app).
   - (If the panel gives an IPv6: `AAAA`, name `@`, Proxied.)
   Delete older `A`/`AAAA`/`CNAME` records for `@` and `www` that point elsewhere.
2. **SSL/TLS → Overview**: **Full (strict)**.
3. **SSL/TLS → Origin Server → Create Certificate**: RSA, hostnames `your-domain.com` and `*.your-domain.com`, 15 years
   → Create. The page shows two boxes; **don't close it yet**.
4. Put them on the server (Mac):
   ```bash
   ssh oddsclub
   sudo nano /etc/ssl/oddsclub/origin.pem      # paste "Origin Certificate" box, Ctrl+O Enter Ctrl+X
   sudo nano /etc/ssl/oddsclub/origin.key      # paste "Private key" box, save the same way
   sudo chmod 600 /etc/ssl/oddsclub/origin.key
   sudo nginx -t && sudo systemctl reload nginx
   ```
   `nginx -t` must say `syntax is ok` and `test is successful`.
5. **SSL/TLS → Edge Certificates**: *Always Use HTTPS* on, *Minimum TLS Version* 1.2, *Automatic HTTPS Rewrites* on.
   (HSTS: later, once everything works.)
6. **Security → Bots**: *Bot Fight Mode* on.

## G. MongoDB Atlas (browser)

1. **Security → Network Access → Add IP Address**: SERVER_IP. If `0.0.0.0/0` is listed, delete it (after the server's IP
   is added; keep your own computer's IP only while you need it, e.g. for step I).
2. **Security → Database Access**: a user just for production, e.g. `oddsclub-prod`, *Autogenerate Secure Password*,
   role *Read and write* on the production database only.
3. **Connect → Drivers**: copy the connection string, put the password in, and the database name before the `?`:
   `mongodb+srv://oddsclub-prod:PASSWORD@cluster0.xxxxx.mongodb.net/oddsclub?retryWrites=true&w=majority`

## H. The settings file (server)

```bash
ssh oddsclub
openssl rand -hex 32           # copy the output: your PAYLOAD_SECRET
sudo -u oddsclub nano /srv/oddsclub/shared/.env
```

Paste and fill (same names as your local `.env`; only what differs is explained):

```bash
DATABASE_URL=mongodb+srv://oddsclub-prod:PASSWORD@cluster0.xxxxx.mongodb.net/oddsclub?retryWrites=true&w=majority
PAYLOAD_SECRET=<the openssl output above: new for production>
NEXT_PUBLIC_SERVER_URL=https://api.your-domain.com   # the API's address (back office, /docs, mobile app)
SITE_URL=https://your-domain.com                  # the website's address (invite links, share images)
CHAT_MASTER_KEY=<SAME as your local .env if you bring your data (step I); else a new one>
R2_ACCOUNT_ID=...
R2_BUCKET=...
R2_ACCESS_KEY_ID=...
R2_SECRET_ACCESS_KEY=...
R2_PUBLIC_URL=https://media.your-domain.com     # if the bucket has a custom domain
VAPID_PUBLIC_KEY=...                            # same pair as local (notifications)
VAPID_PRIVATE_KEY=...
VAPID_SUBJECT=mailto:you@your-domain.com
API_FOOTBALL_KEY=...
STORAGE_DIR=/var/lib/oddsclub/uploads           # used only if you choose "This server" in Settings → Storage
```

Save (Ctrl+O, Enter, Ctrl+X). This file is the API's (`apps/api/.env` points to it). The website's own small file,
`/srv/oddsclub/shared/web.env` (`API_URL`, `SITE_URL`), is written by `setup-server.sh`; check that its `SITE_URL` is
`https://your-domain.com`. Leave out `REDIS_URL` (one process, `docs/SCALING.md`). New `CHAT_MASTER_KEY` if
needed: `node -e "console.log(require('crypto').randomBytes(32).toString('base64'))"`.
**Copy the final `.env` into your password manager**: without `CHAT_MASTER_KEY` chat texts can't be read.

## I. The data (choose one)

- **Bring everything from your computer** (accounts, partners, chat history), on your **Mac**:
  1. `pnpm data:export`
  2. In your local `.env`, temporarily set `DATABASE_URL` to the production string (step G), keep the same
     `CHAT_MASTER_KEY` and `R2_*`, then `pnpm seed`.
  3. Put your local `DATABASE_URL` back.
  Details: `docs/MOVING-DATA.md`.
- **Start empty**: nothing to do. On first start the server fills in the defaults; at `https://api.your-domain.com/admin` you create the first account.

## J. First deploy (server)

```bash
ssh oddsclub
sudo oddsclub-deploy main          # or: sudo oddsclub-deploy staging
```

Downloads the code, installs packages, builds (a few minutes), starts the site and checks it answers. Ends with
`online: <version>` and `Done.` If it stops, the message says why (table at the end).

## K. Check it works

- [ ] `https://your-domain.com` opens; `http://` and `www.` redirect to it.
- [ ] `https://SERVER_IP` does **not** open the site (only Cloudflare reaches it).
- [ ] `/admin`: sign in (or create the first account).
- [ ] **Settings → Storage**: "Cloudflare R2 (server settings)" is used for new uploads, and shows your files.
- [ ] Chat in two browsers: a message arrives live; send a picture and a voice message.
- [ ] Server: `sudo -u oddsclub bash -c 'cd /srv/oddsclub/current/apps/api && pnpm chat:crypto'` → `Master key: set`.
- [ ] `systemctl status oddsclub-api oddsclub-web` → both `active (running)`; `journalctl -u oddsclub-api -n 50` and
      `journalctl -u oddsclub-web -n 50` have no errors.
- [ ] `https://api.your-domain.com/docs` opens the API docs (Swagger).

## L. Finish

- [ ] Provider panel: take a **snapshot** (clean, working server to come back to).
- [ ] Atlas: backups on (or a weekly `pnpm data:export` from your Mac).
- [ ] An uptime monitor (e.g. UptimeRobot, free) on `https://your-domain.com/robots.txt`.
- [ ] 2-factor login on the provider, Cloudflare, Atlas, GitHub.
- [ ] After a few days of everything working: Cloudflare HSTS on.

---

## Every day

| Want to | Command (after `ssh oddsclub`) |
|---|---|
| Put a new version online (after `git push`) | `sudo oddsclub-deploy main` |
| Go back to the previous version | `sudo oddsclub-deploy --rollback` |
| See the live log | `journalctl -u oddsclub-api -f` (API, chat) · `journalctl -u oddsclub-web -f` (website). Ctrl+C to stop |
| Restart the site | `sudo systemctl restart oddsclub-api oddsclub-web` |
| Is it running? | `systemctl status oddsclub-api oddsclub-web` |
| Change a setting | `sudo -u oddsclub nano /srv/oddsclub/shared/.env` then restart |
| Disk / memory | `df -h /` · `free -h` |
| Banned IPs / firewall | `sudo fail2ban-client status sshd` · `sudo ufw status` |
| Refresh Cloudflare's addresses (twice a year) | `sudo oddsclub-harden`, then `sudo bash /usr/local/share/oddsclub/setup-server.sh your-domain.com` |

## When something goes wrong

| Symptom | Look / fix |
|---|---|
| Deploy: `Permission denied (publickey)` at "Code" | The deploy key isn't on GitHub (step E), or added to another repository |
| Deploy: `Remote branch … not found` | Push that branch first, or check its name |
| Deploy: build fails | The message above it says why; the running site wasn't touched. Same build works on your Mac? `pnpm build` |
| Deploy: "didn't start" | It went back to the previous version. The log printed shows why (often a wrong `.env` value) |
| Cloudflare error **521** | Nginx not running: `sudo nginx -t`, `sudo systemctl restart nginx` |
| Cloudflare error **525 / 526** | Certificate: SSL mode must be *Full (strict)* and `origin.pem/.key` from step F |
| Cloudflare error **502** | The site isn't running: `systemctl status oddsclub-api oddsclub-web`, `journalctl -u oddsclub-web -n 100` (an "API unreachable" line there → `journalctl -u oddsclub-api -n 100`) |
| Log: `MongoServerSelectionError` / timeout | Atlas Network Access doesn't list SERVER_IP (step G), or wrong password in `DATABASE_URL` |
| Chat not live, messages only after reload | Something caches `/chat-api/stream`: no "Cache Everything" rule on Cloudflare |
| Can't SSH in | VNC console in the provider panel, root + root password; `ufw status`, `/etc/ssh/sshd_config.d/00-oddsclub.conf` |

## Moving a server that ran the old single service

Before the split (2026-12-12) the server ran one service, `oddsclub`. After `git pull` on the Mac, copy the new files
again (step E's `scp`) and run `setup-server.sh` once more: it installs the two new services and `web.env`, and leaves
the running site alone. Add the `api` DNS record (step F) and `SITE_URL` + the new `NEXT_PUBLIC_SERVER_URL` (step H).
Then `sudo oddsclub-deploy main`: it stops the old service, starts the API and the website, and reloads Nginx.
`--rollback` to a release from before the split starts the old service again.
