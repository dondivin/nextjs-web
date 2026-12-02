/*
 * Load test: how many people can be on the site at once? Guide: docs/LOAD-TEST.md.
 * Plain Node, no packages: this one file can be copied to another computer (run it there, NOT on the server it measures).
 *
 *   node src/scripts/load-test.mjs --url https://test.example --yes test.example [--write]
 *
 * Each simulated person: opens a page, opens the live chat, checks in every minute, looks at pages now and then.
 * With --write some of them sign up (load-test-…@oddsclub.test), type and post in the lounge. TEST DATABASE ONLY:
 * real visitors would see it. Clean up with: pnpm load-test:clean
 * The number of people goes up step by step; it stops at the first step over a limit.
 */
import http from 'node:http'
import https from 'node:https'
import { randomBytes } from 'node:crypto'
import { writeFileSync } from 'node:fs'
import { monitorEventLoopDelay } from 'node:perf_hooks'

const argv = process.argv.slice(2)
const opt = (n, d) => { const i = argv.indexOf('--' + n); return i >= 0 && argv[i + 1] !== undefined && !argv[i + 1].startsWith('--') ? argv[i + 1] : d }
const num = (n, d, min = 0) => { const v = Number(opt(n, d)); if (!Number.isFinite(v) || v < min) { console.error(`--${n}: not a valid number`); process.exit(2) } return v }
if (argv.includes('--help')) {
  console.log(`--url <address>        (default http://localhost:3000)
--yes <host>           required for any address that isn't this computer
--write                also sign up, type and post (test database only)
--steps 25,50,100,…    people online at each step (default 25,50,100,200,300,500,750,1000)
--hold 60              seconds measured at each step
--ramp 10              people joining per second
--chatters 10          % of people who post (--write)
--every 30             seconds between two messages of one person
--pages 120            seconds between two page views of one person
--locale en            language of the pages
--no-assets            don't download the page's scripts and styles
--out load-test.json   where the results go`)
  process.exit(0)
}
const BASE = new URL(opt('url', 'http://localhost:3000'))
const WRITE = argv.includes('--write'), ASSETS = !argv.includes('--no-assets'), LOCALE = opt('locale', 'en')
const STEPS = String(opt('steps', '25,50,100,200,300,500,750,1000')).split(',').map(Number)
const HOLD = num('hold', 60, 5), RAMP = num('ramp', 10, 0.1), CHAT = num('chatters', 10) / 100, EVERY = num('every', 30, 1), PAGES = num('pages', 120, 1), OUT = opt('out', 'load-test.json')
if (STEPS.some((s, i) => !Number.isInteger(s) || s < 1 || (i && s <= STEPS[i - 1]))) { console.error('--steps: whole numbers, going up'); process.exit(2) }
if (CHAT > 1) { console.error('--chatters: 0 to 100'); process.exit(2) }
const local = ['localhost', '127.0.0.1', '[::1]'].includes(BASE.hostname)
if (!local && opt('yes') !== BASE.hostname) {
  console.error(`This puts heavy load on ${BASE.hostname}. Only test a server you own; to confirm add: --yes ${BASE.hostname}`)
  process.exit(2)
}
/** Over one of these = too many people. */
const LIMITS = { errors: 1, pageP95: 3000, helloP95: 5000, postP95: 2000, msgP95: 2000, dropped: 1 }

const lib = BASE.protocol === 'https:' ? https : http
const agent = new lib.Agent({ keepAlive: true, maxSockets: 2000 })
const RUN = randomBytes(3).toString('hex'), TAG = 'load-test-' + RUN
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
const jitter = (s) => s * 1000 * (0.5 + Math.random())
let on = true, M
const fresh = () => ({ page: [], hello: [], post: [], msg: [], ok: 0, err: 0, slow: 0, sent: 0, expected: 0, got: 0, dropped: 0, bytes: 0, why: {}, t0: Date.now() })
M = fresh()
const bad = (why) => { M.err++; M.why[why] = (M.why[why] || 0) + 1 }

function request(method, path, { body, headers = {}, cookie, again = false } = {}) {
  return new Promise((resolve, reject) => {
    const data = body === undefined ? undefined : JSON.stringify(body)
    const r = lib.request(new URL(path, BASE), { method, agent, headers: { 'accept-encoding': 'identity', 'sec-fetch-site': 'same-origin', ...(method === 'POST' ? { origin: BASE.origin } : {}), ...(data ? { 'content-type': 'application/json', 'content-length': Buffer.byteLength(data) } : {}), ...(cookie ? { cookie } : {}), ...headers } }, (res) => {
      const chunks = []
      res.on('data', (c) => { M.bytes += c.length; chunks.push(c) })
      res.on('end', () => resolve({ status: res.statusCode, headers: res.headers, text: Buffer.concat(chunks).toString() }))
      res.on('error', reject)
    })
    r.setTimeout(20_000, () => r.destroy(new Error('timeout')))
    // a kept-alive connection the server closed just as we reused it: browsers quietly try again, so do we (once)
    r.on('error', (e) => { if (r.reusedSocket && !again && e.code === 'ECONNRESET') request(method, path, { body, headers, cookie, again: true }).then(resolve, reject); else reject(e) })
    r.end(data)
  })
}
async function timed(list, what, fn) {
  const t = performance.now()
  try {
    const r = await fn()
    if (r.status === 429) { M.slow++; return r }   // slow mode: a rule, not a failure
    if (r.status >= 400) { bad(`${what} ${r.status}`); return r }
    M.ok++; M[list].push(performance.now() - t)
    return r
  } catch (e) { bad(`${what} ${e.code || e.message}`); return null }
}
const post = (u, action, body) => request('POST', '/chat-api/' + action, { body, cookie: u.cookie, headers: { 'x-oc-locale': LOCALE } })

async function page(first) {
  const r = await timed('page', 'page', () => request('GET', '/' + LOCALE))
  if (!first || !ASSETS || !r || r.status !== 200) return
  const files = [...new Set(r.text.match(/\/_next\/static\/[^"'\\\s)<>]+?\.(?:js|css|woff2)/g) || [])]
  await Promise.all(files.map(async (f) => { try { const a = await request('GET', f); if (a.status >= 400) bad('asset ' + a.status); else M.ok++ } catch (e) { bad('asset ' + (e.code || e.message)) } }))
}

const streams = new Set()   // open and said hello
function openStream(u) {
  if (!on) return
  const t = performance.now()
  let buf = '', hello = false, ended = false, r
  const end = (why) => {
    if (ended) return
    ended = true; clearTimeout(timer); streams.delete(u); r.destroy()
    if (!on) return
    if (hello) M.dropped++
    bad('stream ' + why)
    setTimeout(() => openStream(u), 3000)   // like the browser
  }
  const timer = setTimeout(() => end('no hello'), 20_000)
  r = lib.request(new URL('/chat-api/stream?locale=' + LOCALE, BASE), { agent: false, headers: { accept: 'text/event-stream', 'sec-fetch-site': 'same-origin', ...(u.cookie ? { cookie: u.cookie } : {}) } }, (res) => {
    if (res.statusCode !== 200) { end(String(res.statusCode)); return }
    res.setEncoding('utf8')
    res.on('data', (c) => {
      M.bytes += Buffer.byteLength(c)
      buf += c
      let i
      while ((i = buf.indexOf('\n\n')) >= 0) {
        const ev = buf.slice(0, i); buf = buf.slice(i + 2)
        if (!hello) {
          const c = /"type":"hello","conn":"([^"]+)"/.exec(ev)
          if (c && u.cookie && ev.includes('"uid":null,"staff"')) { end('not signed in'); return }
          if (c) { hello = true; clearTimeout(timer); u.conn = c[1]; streams.add(u); M.ok++; M.hello.push(performance.now() - t); presence(u) }
          else if (ev.includes('"type":"error"')) { end('error event'); return }
        } else if (ev.startsWith('data: {"profiles"') || ev.startsWith('data: {"type":"msg"')) {
          const c = ev.match(new RegExp('"clientId":"' + TAG + '-(\\d+)-(\\d+)"'))
          if (c && Number(c[1]) >= M.t0) { M.got++; M.msg.push(Date.now() - Number(c[1])) }   // (only messages of this step)
        }
      }
    })
    res.on('end', () => end('closed')); res.on('error', (e) => end(e.code || 'error')); res.on('close', () => end('closed'))
  })
  r.on('error', (e) => end(e.code || 'error'))
  u.close = () => { ended = true; clearTimeout(timer); r.destroy() }
  r.end()
}
const presence = (u, typing = false) => u.conn && timed('post', 'presence', () => post(u, 'presence', { conn: u.conn, room: u.n % 2 ? null : 'lounge', typing }))

async function signUp(i) {
  const letters = [...String(i)].map((d) => 'abcdefghij'[d]).join('')
  const r = await request('POST', '/chat-api/signup', { headers: { 'x-oc-locale': LOCALE }, body: { name: `Load ${RUN.replace(/\d/g, (d) => 'ghijklmnop'[d])} ${letters}`, email: `${TAG}-${i}@oddsclub.test`, password: randomBytes(12).toString('hex') } })
  const cookie = [].concat(r.headers['set-cookie'] || []).map((c) => c.split(';')[0]).join('; ')
  if (r.status !== 200 || !cookie) throw new Error(`sign-up failed (${r.status}): ${r.text.slice(0, 200)}`)
  const ru = await request('POST', '/chat-api/rules', { cookie, body: {} })
  if (ru.status !== 200) throw new Error('accepting the rules failed: ' + ru.text.slice(0, 200))
  return cookie
}
const LINES = ['What a match tonight', 'That was never a penalty', 'The keeper saved them again', 'Late goal unbelievable', 'Who do you back this weekend', 'Half time and still all to play for', 'Good evening everyone', 'Great pass in midfield']
let seq = 0
async function sendMessage(u) {
  await presence(u, true); await sleep(1500)
  if (!on || !u.conn) return
  const m = M, at = Date.now(), listeners = streams.size
  const r = await timed('post', 'send', () => post(u, 'send', { room: 'lounge', text: LINES[++seq % LINES.length], clientId: `${TAG}-${at}-${seq}`.slice(0, 40) }))
  if (r && r.status === 200 && m === M) { M.sent++; M.expected += listeners }
  presence(u)
}
const loop = async (sec, fn) => { await sleep(Math.random() * sec * 1000); while (on) { await fn(); await sleep(jitter(sec)) } }
const users = []
async function join(n) {
  const u = { n, cookie: cookies[n] || '', conn: null }
  users.push(u)
  page(true)
  openStream(u)
  loop(PAGES, () => page(false)); loop(60, () => presence(u))
  if (u.cookie) loop(EVERY, () => sendMessage(u))
}

const pct = (a, p) => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y); return Math.round(s[Math.min(s.length - 1, Math.ceil(s.length * p) - 1)]) }
const ms = (v) => (v === null ? '-' : v + ' ms')
const rows = [], lag = monitorEventLoopDelay({ resolution: 20 })
let cookies = {}, clean = false
const save = () => writeFileSync(OUT, JSON.stringify({ url: BASE.origin, at: new Date().toISOString(), write: WRITE, hold: HOLD, every: EVERY, pages: PAGES, chatters: CHAT * 100, limits: LIMITS, rows }, null, 2))
function finish(code) {
  if (clean) return
  clean = true; on = false
  users.forEach((u) => u.close?.())
  save()
  console.log(`\nResults: ${OUT}`)
  if (WRITE) console.log('Test accounts and messages are still in the database: see docs/LOAD-TEST.md → Clean up.')
  process.exit(code)
}
process.on('SIGINT', () => finish(130))

async function main() {
  const probe = await request('GET', '/' + LOCALE)
  if (probe.status !== 200) throw new Error(`/${LOCALE} answered ${probe.status}`)
  if (!probe.text.includes('/_next/static/')) throw new Error('this does not look like the site')
  for (let i = 0; i < 10; i++) await request('GET', '/' + LOCALE)   // warm up: the first pages after a start are slow
  console.log(`${BASE.origin} · run ${RUN} · ${WRITE ? `${CHAT * 100}% post every ~${EVERY} s` : 'read only (add --write for messages)'}`)
  if (WRITE) {
    const every = CHAT > 0 ? Math.max(1, Math.round(1 / CHAT)) : Infinity
    const last = STEPS[STEPS.length - 1], who = []
    for (let i = 0; i < last; i += every) who.push(i)
    console.log(`Creating ${who.length} test accounts…`)
    for (let k = 0; k < who.length; k += 4) await Promise.all(who.slice(k, k + 4).map(async (i) => { cookies[i] = await signUp(i) }))
  }
  console.log('\npeople  page p95   chat open p95  post p95   message p95  delivered  errors  dropped  Mbit/s  test lag')
  for (const target of STEPS) {
    M = fresh()
    while (users.length < target) { join(users.length); await sleep(1000 / RAMP) }
    // people arriving are part of the measure; then a steady period
    const joined = M
    await sleep(4000)
    const helloP95 = pct(joined.hello, 0.95), joinErr = joined.err, joinOk = joined.ok, joinDropped = joined.dropped, joinWhy = joined.why
    M = fresh(); lag.reset(); lag.enable()
    await sleep(HOLD * 1000)
    const m = M, secs = (Date.now() - m.t0) / 1000
    lag.disable()
    const all = m.ok + m.err + joinOk + joinErr, errors = all ? ((m.err + joinErr) / all) * 100 : 100
    const why = { ...joinWhy }; for (const k in m.why) why[k] = (why[k] || 0) + m.why[k]
    const row = {
      people: target, online: streams.size, pageP95: pct([...m.page, ...joined.page], 0.95), helloP95, postP95: pct(m.post, 0.95), msgP50: pct(m.msg, 0.5), msgP95: pct(m.msg, 0.95),
      sent: m.sent, delivered: m.expected ? Math.min(100, Math.round((m.got / m.expected) * 1000) / 10) : null, errors: Math.round(errors * 100) / 100,
      dropped: Math.round(((m.dropped + joinDropped) / target) * 1000) / 10, slowMode: m.slow, mbit: Math.round(((m.bytes * 8) / secs / 1e6) * 10) / 10, lagMs: Math.round(lag.percentile(95) / 1e6), why,
    }
    row.over = [
      row.errors > LIMITS.errors && 'errors', row.pageP95 > LIMITS.pageP95 && 'pages slow', row.helloP95 > LIMITS.helloP95 && 'chat slow to open', row.postP95 > LIMITS.postP95 && 'posting slow',
      row.msgP95 > LIMITS.msgP95 && 'messages late', row.dropped > LIMITS.dropped && 'connections dropped', row.online < target * 0.99 && 'not everyone connected', row.delivered !== null && row.delivered < 97 && 'messages missing',
    ].filter(Boolean)
    // the testing computer itself was overloaded: its numbers say nothing about the server
    row.invalid = row.lagMs > 120
    rows.push(row); save()
    console.log([String(target).padEnd(7), ms(row.pageP95).padEnd(10), ms(row.helloP95).padEnd(14), ms(row.postP95).padEnd(10), ms(row.msgP95).padEnd(12), (row.delivered === null ? '-' : row.delivered + '%').padEnd(10), (row.errors + '%').padEnd(7), (row.dropped + '%').padEnd(8), String(row.mbit).padEnd(7), row.lagMs + ' ms'].join(' '))
    if (row.slowMode) console.log(`        ${row.slowMode} messages refused by slow mode (set it to 0 or raise --every)`)
    if (Object.keys(why).length) console.log('        ' + Object.entries(why).map(([k, v]) => `${k} ×${v}`).join(', '))
    if (WRITE && CHAT > 0 && !row.sent) row.over.push('no message could be sent')
    if (row.invalid) { console.log('\nSTOP: this computer is too busy to measure (test lag). Use a stronger one or several.'); break }
    if (row.over.length) { console.log('\nLIMIT: ' + row.over.join(', ')); break }
  }
  const good = rows.filter((r) => !r.over.length && !r.invalid).pop(), lastRow = rows[rows.length - 1]
  console.log(good ? `\nFine up to ${good.people} people online${lastRow === good ? ' (the highest step: the limit was not reached)' : ''}. Plan for about ${Math.round(good.people * 0.7)} (30% spare).` : '\nEven the first step was over a limit.')
  if (good && !WRITE) console.log('Read-only run: without messages. Repeat with --write on a test database for a real figure.')
  finish(good ? 0 : 1)
}
main().catch((e) => { console.error('Load test stopped: ' + e.message); finish(1) })
