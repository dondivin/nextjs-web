# Load test

How many people can be online at once? `src/scripts/load-test.mjs` simulates them (plain Node, no packages).

## Before

- **Use a test database, never the live one.** `--write` creates accounts and posts in the lounge; real visitors would see it.
  On the VPS before launch: `DATABASE_URL` → a new database (e.g. `oddsclub_loadtest`) with realistic content
  (`docs/MOVING-DATA.md`), on the same kind of server / region as the real one. Restart the app.
- Chat settings → slow mode **0**, lounge open to members.
- `NEXT_PUBLIC_SERVER_URL` must be exactly the tested address (otherwise sign-in is refused).
- Run it from **another computer** with a good connection, not on the VPS. Copy just the `.mjs` file there. Raise the limit of
  open files first: `ulimit -n 10000`. Cloudflare or the host may block such traffic from one address: test the server's own
  test domain, and check that the host allows load tests.

## Run

```bash
# read only
node load-test.mjs --url https://test.yourdomain --yes test.yourdomain
# the real figure: 10% of people chatting
node load-test.mjs --url https://test.yourdomain --yes test.yourdomain --write
# a busy match: more chatting
node load-test.mjs --url https://test.yourdomain --yes test.yourdomain --write --chatters 25 --every 15
```
`--yes` repeats the host name on purpose. `--help` lists the options. Run each test three times, also once with Redis and
several processes (`docs/SCALING.md`). Watch `htop` and `pm2 monit` on the VPS.

## Read the result

It stops at the first step over a limit: errors > 1%, page or chat opening slow (p95 > 3 s / 5 s), posting or messages
> 2 s, connections dropped > 1%, under 97% of messages delivered. p95 = 95 of 100 were faster.
"Test lag" over 120 ms = the testing computer is overloaded: not a server result. Mbit/s is what people received during the
steady part, uncompressed (the arrival downloads are not in it). Plan for 70% of the last good step.

Not simulated: photos, voice, private chats, groups, push, back-office work, images from R2, browser drawing.
One address also means one network path: real visitors on slow phones differ.

## Clean up

```bash
pnpm load-test:clean                    # shows what would go, and the database's name
pnpm load-test:clean --yes <database>   # removes the test messages and accounts, nothing else
```
It works on the `DATABASE_URL` of `.env`: read the name before confirming. A throwaway database can simply be dropped.
