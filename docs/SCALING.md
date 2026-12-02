# Several server processes (Redis)

One process needs none of this: leave `REDIS_URL` empty. Use it when one CPU core is no longer enough.

## Set up (VPS, Ubuntu)

1. On your computer: `pnpm add ioredis`, commit `package.json` + `pnpm-lock.yaml`. On the server: `pnpm install --frozen-lockfile && pnpm build`.
2. `sudo apt install redis-server`, then in `/etc/redis/redis.conf`: `bind 127.0.0.1 ::1`, `requirepass <long random letters and numbers>`,
   `maxmemory 256mb`, `maxmemory-policy noeviction`, `save ""` (nothing needs storing); `sudo systemctl restart redis-server`.
   **Never open port 6379**: message texts pass through Redis decrypted (they are not stored).
3. `.env`: `REDIS_URL=redis://:<password>@127.0.0.1:6379`. Two sites on one Redis: give each its own `REDIS_PREFIX`.
   All processes: same build, same `.env` (also the same `PAYLOAD_SECRET` and `CHAT_MASTER_KEY`).
4. Start 3 processes (4 cores: one stays for nginx / Redis), each on its own port:

```bash
pm2 delete oddsclub
for p in 3001 3002 3003; do PORT=$p NODE_OPTIONS="--no-deprecation --max-old-space-size=1024" \
  pm2 start node_modules/next/dist/bin/next --name oddsclub-$p --interpreter node -- start -p $p; done
pm2 save
```

5. nginx: above `server`, and use `proxy_pass http://oddsclub;` in both locations of docs/DEPLOYMENT.md:

```nginx
upstream oddsclub { least_conn; server 127.0.0.1:3001; server 127.0.0.1:3002; server 127.0.0.1:3003; }
```
   No sticky sessions needed. Many open chats: `worker_connections 8192;` and `worker_rlimit_nofile 20000;` in nginx.conf.

**Updating:** build, then restart all processes together (a mix of two builds breaks back-office forms).
**Without R2**, uploads are on local disk: fine for processes on one machine only.

## How it works (`src/chat/cluster.ts`, `hub.ts`)

- Events, presence, account removal, cache / key clearing go to the other processes by pub/sub.
- Slow mode and albums are small expiring Redis values. Football sync, media clean-up and the start-up seed hold a lock.
- Redis down: site and chat continue, but people on different processes don't see each other live; locked jobs pause
  (on start, the seed is skipped). When it returns, tabs reconnect and reload what they missed.
- `REDIS_URL` set but `ioredis` missing: the log says so (`[cluster]`); run one process until fixed.
- Audiences passed to `broadcast` are plain data (`{staff, signedIn, uids, all}`), never functions.
- Presence sends only changes (`peersDelta`), also with one process.

## Check

Open the chat in several browsers: messages, typing and online dots must appear in all; `redis-cli -a … pubsub numsub oddsclub:events`
shows one subscriber per process.
