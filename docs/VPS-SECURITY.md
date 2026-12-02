# VPS security — what to do, in order

The full step-by-step is docs/VPS-SETUP.md; this page explains the security part.

For the Cloud VPS 4 (Ubuntu 24.04, 4 vCPU, 8 GB, 100 GB), domain on Cloudflare, MongoDB Atlas, one Node process.
Do all of this **before** the site goes online. The server part is scripted: `deploy/vps/harden.sh`.

## The idea in one picture

```
visitor ──HTTPS──> Cloudflare (proxy, WAF) ──HTTPS (origin certificate)──> VPS :443 Nginx ──> 127.0.0.1:3000 Node
                                                                              │
you (Mac) ──SSH key only, user "deploy"──> VPS :22                            └──> MongoDB Atlas (only this IP allowed)
```

- Only 3 doors are open: SSH (key only) and 80/443 (**only from Cloudflare's addresses**: nobody can reach the server
  directly, bypassing Cloudflare's protection).
- The site runs as its own user `oddsclub` that cannot log in; the app port 3000 is never open to the internet.
- Secrets live in one file, `/srv/oddsclub/.env`, readable only by that user.

---

## Step 1 — When ordering the VPS (provider panel)

- [ ] Image: **Ubuntu 24.04**.
- [ ] If the panel lets you add an SSH key, paste the public key (`cat ~/.ssh/oddsclub_vps.pub`).
- [ ] Root password: let the panel generate a long one; keep it in your password manager. **Never send it in a chat.**
      It is only needed for the very first login and for the emergency web console (VNC).
- [ ] Note the server's IPv4 (and IPv6).

## Step 2 — Put your key on the server (from your Mac, once)

Skip if you added the key in the panel.

```bash
ssh-copy-id -i ~/.ssh/oddsclub_vps.pub root@SERVER_IP     # asks the root password one last time
ssh -i ~/.ssh/oddsclub_vps root@SERVER_IP                  # must log in WITHOUT a password
```

## Step 3 — Run the security script

```bash
scp -i ~/.ssh/oddsclub_vps deploy/vps/harden.sh root@SERVER_IP:/root/
ssh -t -i ~/.ssh/oddsclub_vps root@SERVER_IP bash /root/harden.sh
```

It asks one question: the **sudo password** for the new user `deploy` (choose it, keep it in your password manager).

What it does:

| # | What | Why |
|---|---|---|
| 1 | Installs all updates; firewall, fail2ban, auto-updates, time sync; clock on UTC | Known holes closed from day 1 |
| 2 | User `deploy` (your login, sudo) with your key; user `oddsclub` (runs the site, no login); folders `/srv/oddsclub`, `/var/lib/oddsclub/uploads` | Never work as root; a hole in the site doesn't give a shell |
| 3 | SSH: **key only**, **no root login**, only `deploy` may log in, 3 tries, no forwarding | Password guessing becomes impossible |
| 4 | Firewall: everything closed except SSH (rate limited) and 80/443 **from Cloudflare only** | Nobody bypasses Cloudflare; MongoDB/Redis/3000 never exposed |
| 5 | fail2ban: 5 failed SSH logins → banned 1 h, longer for repeat offenders | Less noise and brute force |
| 6 | Security updates installed every day, reboot at 04:30 UTC if a kernel update needs it | Stays patched without you |
| 7 | Kernel network hardening (spoofing, redirects, SYN flood) | Standard safe settings |
| 8 | 4 GB swap | `pnpm build` on 8 GB RAM won't kill the running site |
| 9 | System logs capped at 500 MB | The disk doesn't fill with logs |

Then, **in a second terminal** (keep the root one open until this works):

```bash
ssh -i ~/.ssh/oddsclub_vps deploy@SERVER_IP
sudo -v          # sudo password works
```

Add to `~/.ssh/config` on your Mac so it's just `ssh oddsclub`:

```
Host oddsclub
  HostName SERVER_IP
  User deploy
  IdentityFile ~/.ssh/oddsclub_vps
  IdentitiesOnly yes
```

Locked out? Use the provider's web console (VNC) with the root password; the firewall and SSH settings are in
`/etc/ufw`, `/etc/ssh/sshd_config.d/00-oddsclub.conf`.

## Step 4 — Cloudflare (dashboard of your domain)

- [ ] **DNS**: `A` record (and `AAAA` for IPv6) → the VPS IP, **Proxied (orange cloud)**. Must be proxied: the firewall
      only lets Cloudflare in.
- [ ] **SSL/TLS → Overview**: mode **Full (strict)**.
- [ ] **SSL/TLS → Origin Server → Create Certificate** (15 years, your domain + `*.domain`). Save the certificate and
      the private key — they go on the server in the deploy step (`/etc/ssl/oddsclub/`, key readable by root only).
- [ ] **SSL/TLS → Edge Certificates**: *Always Use HTTPS* on, *Minimum TLS* 1.2, *Automatic HTTPS Rewrites* on.
      HSTS: turn on **after** everything works (it's hard to undo).
- [ ] **Security → Bots**: *Bot Fight Mode* on. **Security → WAF**: managed rules on (free plan: the free managed set).
- [ ] **Rate limiting rule** (free plan has one): path contains `/api/` or the sign-in page, e.g. 20 requests / 10 s per IP.
- [ ] Don't cache the chat: the default (no HTML caching) is right; never add a "Cache Everything" rule on `/chat-api/*`.

## Step 5 — Outside services

- [ ] **MongoDB Atlas → Network Access**: add the VPS IP; **remove `0.0.0.0/0`** if it is there. Keep your own IP only while
      you need it.
- [ ] Atlas user for the app: role limited to the `oddsclub` database, long generated password.
- [ ] **Cloudflare R2**: API token with *Object Read & Write* on **this bucket only** (not account-wide).
- [ ] Turn on **2-factor login** for: the VPS provider, Cloudflare, MongoDB Atlas, GitHub.

## Step 6 — The site itself (done by `deploy/vps/setup-server.sh` and docs/VPS-SETUP.md steps E–H)

- [ ] Runs as `oddsclub` under systemd (`deploy/vps/oddsclub.service`, sandboxed), listening on **127.0.0.1:3000** only.
- [ ] `/srv/oddsclub/.env`: owner `oddsclub`, mode **600**. New `PAYLOAD_SECRET` for production (`openssl rand -hex 32`).
- [ ] `CHAT_MASTER_KEY`: a copy kept **off the server** (password manager). Without it chat texts and storage keys
      can't be read.
- [ ] Nginx: Cloudflare origin certificate, real visitor IP from `CF-Connecting-IP` (only trusted from Cloudflare ranges),
      `client_max_body_size 12m`, `server_tokens off`, a default server that drops requests for unknown hostnames.
- [ ] If uploads are stored on this server: `STORAGE_DIR=/var/lib/oddsclub/uploads` (outside the code folder).
- [ ] Back office owner account: long unique password. Remove test accounts.
- [ ] Don't run the app with Docker port publishing (`-p 3000:3000`): Docker opens ports **around** the firewall.

## Step 7 — Backups and keeping an eye on it

- [ ] Provider **snapshot** right after this setup (a clean, secure starting point), and before big changes.
- [ ] Atlas backups on (included in paid tiers; on the free tier use `pnpm data:export` regularly, see docs/DEPLOYMENT.md).
- [ ] If uploads are on this server: copy `/var/lib/oddsclub/uploads` off the server regularly (e.g. to R2).
- [ ] An uptime monitor (e.g. UptimeRobot, free) on `https://your-domain/`.
- [ ] Now and then: `sudo fail2ban-client status sshd`, `sudo ufw status`, `df -h`, `journalctl -p err -b`.
- [ ] Cloudflare adds addresses rarely; re-run `sudo oddsclub-harden` twice a year to refresh the firewall list.
