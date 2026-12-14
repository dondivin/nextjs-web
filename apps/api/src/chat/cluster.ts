/*
 * Several server processes, one chat (optional). With REDIS_URL set, the processes talk through Redis:
 *   publish / onCluster   events for the other processes (pub/sub; never stored)
 *   shared get / set      small short-lived values (slow mode, albums, sync status)
 *   holdLock              jobs only one process may run (football sync, media clean-up, seed)
 * Without REDIS_URL everything stays in this process, as before. Full guide: docs/SCALING.md.
 * Message events pass through Redis decrypted: keep it private (127.0.0.1 + password) and don't log its traffic.
 * Never used by scripts (pnpm seed…) or the build: only inside the Next server.
 */
import { randomUUID } from 'crypto'
import { createRequire } from 'module'

type Redis = {
  on(ev: string, fn: (...a: never[]) => void): unknown
  subscribe(ch: string): Promise<unknown>
  publish(ch: string, msg: string): Promise<unknown>
  get(k: string): Promise<string | null>
  set(k: string, v: string, ...opts: (string | number)[]): Promise<string | null>
  pexpire(k: string, ms: number): Promise<unknown>
}
type Handler = (data: never, from: string) => void
type State = { id: string; started: boolean; cmd: Redis | null; handlers: Map<string, Handler>; lastLog: number }
const g = globalThis as unknown as { __ocCluster?: State }
const S: State = g.__ocCluster || (g.__ocCluster = { id: randomUUID(), started: false, cmd: null, handlers: new Map(), lastLog: 0 })

const PREFIX = process.env.REDIS_PREFIX || 'oddsclub'
const CHANNEL = PREFIX + ':events'
const key = (k: string) => PREFIX + ':' + k

/** Is this server one of several? */
export const clusterOn = () => !!process.env.REDIS_URL && process.env.NEXT_RUNTIME === 'nodejs' && process.env.NEXT_PHASE !== 'phase-production-build'

function complain(e: unknown) {
  if (Date.now() - S.lastLog < 10_000) return
  S.lastLog = Date.now()
  console.error('[cluster] Redis: ' + (e instanceof Error ? e.message : String(e)))
}

export function startCluster() {
  if (!clusterOn() || S.started) return
  S.started = true
  try {
    const name = 'ioredis'   // loaded only when used (same idea as web-push)
    const mod = createRequire(process.cwd() + '/package.json')(name)
    const Ctor = (mod.default || mod) as new (url: string, o: object) => Redis
    const url = process.env.REDIS_URL as string
    const cmd = new Ctor(url, { maxRetriesPerRequest: 1, commandTimeout: 1000 })
    const sub = new Ctor(url, { maxRetriesPerRequest: null, autoResubscribe: false })
    cmd.on('error', complain); sub.on('error', complain)
    sub.on('message', ((_ch: string, raw: string) => {
      try {
        const m = JSON.parse(raw) as { from: string; t: string; d: never }
        if (m.from !== S.id) S.handlers.get(m.t)?.(m.d, m.from)
      } catch (e) { complain(e) }
    }) as never)
    let lost = false
    sub.on('close', () => { lost = true })
    sub.on('ready', () => {
      sub.subscribe(CHANNEL).then(() => {
        S.handlers.get('connected')?.({ again: lost } as never, S.id)
        lost = false
      }).catch(complain)
    })
    S.cmd = cmd
  } catch (e) {
    console.error('[cluster] REDIS_URL is set but Redis could not be started (pnpm add ioredis). Run ONE process until this is fixed.', e)
  }
}

/** Tell the other processes. Never throws. */
export function publish(t: string, d: unknown) {
  if (!clusterOn()) return
  startCluster()
  S.cmd?.publish(CHANNEL, JSON.stringify({ from: S.id, t, d })).catch(complain)
}
/** React to an event from another process ('connected' = this process has (re)joined). One handler per event. */
export function onCluster<T>(t: string, fn: (data: T, from: string) => void) { S.handlers.set(t, fn as Handler) }

/* Redis not answering: don't make every message wait for it; shared values are skipped for 5 s, then tried again. */
let skipUntil = 0
const skip = (e: unknown) => { skipUntil = Date.now() + 5000; complain(e) }

export async function sharedGet(k: string): Promise<string | null> {
  if (!clusterOn() || Date.now() < skipUntil) return null
  startCluster()
  try { return (await S.cmd?.get(key(k))) ?? null } catch (e) { skip(e); return null }
}
export async function sharedSet(k: string, v: string, ms: number) {
  if (!clusterOn() || Date.now() < skipUntil) return
  startCluster()
  try { await S.cmd?.set(key(k), v, 'PX', ms) } catch (e) { skip(e) }
}

/** True when this process may run the job now. Holding it again extends it. Alone (no Redis configured): always true. */
export async function holdLock(name: string, ms: number): Promise<boolean> {
  if (!clusterOn()) return true
  startCluster()
  if (!S.cmd) return false
  const k = key('lock:' + name)
  try {
    if (await S.cmd.set(k, S.id, 'PX', ms, 'NX')) return true
    if ((await S.cmd.get(k)) !== S.id) return false
    await S.cmd.pexpire(k, ms)
    return true
  } catch (e) { complain(e); return false }   // Redis down: nobody runs the job rather than everybody
}
