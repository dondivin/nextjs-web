import type { Payload } from 'payload'
import { boardStatus, economyPlan, footballAccount, FootballBusy, footballGet, footballKey, oneXTwo, QUOTA, type ApiFixture, type ApiLiveOdds, type ApiOdds } from './api'
import { broadcastMatches } from '../chat/hooks'
import { syncMatchEvents } from './events'
import { saveDetails } from './details'
import { clusterOn, holdLock, onCluster, publish, sharedGet, sharedSet } from '../chat/cluster'

/*
 * API-Football → the `matches` collection (source: 'api'). The board, the 3D phone and the match chat rooms read that
 * collection as before, so they need nothing new; live changes reach open pages through the usual matches broadcast.
 *
 * Runs in the server process (with several: only in the one holding the lock), every 15 s, doing only what is due:
 *                                              paid plan        Free plan (100 calls a day: "economy")
 *   fixtures: one call per day of the window    every 10 min     every 6 h     (/fixtures?date=…, kept: followed leagues)
 *   live scores: one call, followed leagues     every 30 s       every 5 min   (only while a match is on / about to start)
 *   pre-match odds, chosen bookmaker, per match every 3 h        once a day, next 10 matches   (/odds?fixture=…&bet=1)
 *   live odds ("Fulltime Result")               every 60 s       —
 *   goals + cards → match chat, with live scores: free when the live list carries them; else /fixtures?ids=… (20 a call)
 *                                               each live pass   only when a score changed
 *   plan + calls left (/status, free of charge) every 30 min
 *   match details (stats, line-ups…): free with the answers by id above (live + just finished)
 * On demand (visitors, back office; src/football/ondemand.ts): one match's details when it is opened and not stored yet;
 * older days of results when the history runs out. Capped per minute, never when the quota is low.
 * Fixtures and odds go by date / by match, never by season: Free plans refuse current seasons by league ("try 2022 to
 * 2024") but answer by date, and it costs fewer calls on any plan. Each step stands alone (a refused call doesn't stop
 * live scores). Low quota → no odds and slower live scores; below a reserve → pause until the next day. The per-minute
 * limit (Free: 10) is respected: the rest waits for the next pass.
 * Off (no key, switched off, no leagues): nothing is called and the API matches leave the board.
 */
const TICK = 15_000
const PAID = { fixtures: 10 * 60e3, live: 30e3, odds: 3 * 3600e3, liveOdds: 60e3, account: 30 * 60e3 }
const ECO = { fixtures: 6 * 3600e3, live: 5 * 60e3, odds: 24 * 3600e3, liveOdds: Infinity, account: 30 * 60e3 }
type Step = keyof typeof PAID
const every = (k: Step) => (economyPlan() ? ECO : PAID)[k]
export const low = () => QUOTA.dayLeft != null && QUOTA.dayLeft < Math.max(10, (QUOTA.dayLimit || 0) * 0.04)        // no odds, live slower
const exhausted = () => QUOTA.dayLeft != null && QUOTA.dayLeft < Math.max(3, (QUOTA.dayLimit || 0) * 0.02)  // pause
const ODDS_PER_PASS = () => (economyPlan() ? 3 : 20)      // stays under the per-minute limit; the rest next pass
const ODDS_MAX_MATCHES = () => (economyPlan() ? 10 : 80)  // soonest first
const CTX = { footballSync: true }   // tells the matches hook not to broadcast every single write (we broadcast once per pass)

type Settings = { enabled: boolean; leagues: { id?: string | null; leagueId: number; name: string; country?: string | null; logo?: string | null; season: number }[]; daysAhead: number; keepFinishedHours: number; bookmakerId: number | null; bookmakerName: string | null; matchEvents: boolean }
type Track = { status: 'upcoming' | 'live' | 'ft'; start: number; league: number; hidden: boolean; score?: string }
export type FootballStatus = {
  hasKey: boolean; running: boolean; lastRun: number | null; lastOk: number | null; lastError: string | null; lastErrorAt: number | null
  tracked: number; live: number; quota: typeof QUOTA; economy: boolean
}

const g = globalThis as unknown as { __ocFootball?: { timer: ReturnType<typeof setInterval> | null; running: boolean; last: Record<Step, number>; lastRun: number | null; lastOk: number | null; lastError: string | null; lastErrorAt: number | null; track: Map<number, Track>; oddsAt: Map<number, number>; wasOn: boolean | null; pausedUntil: number } }
const S = g.__ocFootball || (g.__ocFootball = { timer: null, running: false, last: { fixtures: 0, live: 0, odds: 0, liveOdds: 0, account: 0 }, lastRun: null, lastOk: null, lastError: null, lastErrorAt: null, track: new Map(), oddsAt: new Map(), wasOn: null, pausedUntil: 0 })
if (!S.oddsAt) S.oddsAt = new Map()   // (state kept across a hot reload in development)
if (typeof S.pausedUntil !== 'number') S.pausedUntil = 0

export async function settings(payload: Payload): Promise<Settings> {
  const s = await payload.findGlobal({ slug: 'football-settings', depth: 0, overrideAccess: true })
  return {
    enabled: !!s.enabled,
    leagues: (s.leagues || []).filter((l) => l.leagueId && l.season) as Settings['leagues'],
    daysAhead: Math.max(0, Math.min(7, Number(s.daysAhead ?? 2))),
    keepFinishedHours: Math.max(0, Math.min(48, Number(s.keepFinishedHours ?? 3))),
    bookmakerId: s.bookmakerId ? Number(s.bookmakerId) : null,
    bookmakerName: s.bookmakerName || null,
    matchEvents: s.matchEvents !== false,
  }
}

const day = (offset: number) => new Date(Date.now() + offset * 86400e3).toISOString().slice(0, 10)

/** What a fixture looks like in the `matches` collection. */
function fixtureData(f: ApiFixture, cfg: Settings) {
  const status = boardStatus(f.fixture.status.short)
  const start = f.fixture.timestamp * 1000
  // finished: stays until ~2 h after kick-off + the chosen hours; postponed / cancelled / abandoned: off the board
  const hidden = status === null || (status === 'ft' && start + (2 + cfg.keepFinishedHours) * 3600e3 < Date.now())
  return {
    league: f.league.name.slice(0, 80),
    country: (f.league.country || '').slice(0, 60) || null,
    leagueLogo: f.league.logo || null,
    home: f.teams.home.name.slice(0, 60),
    away: f.teams.away.name.slice(0, 60),
    homeLogo: f.teams.home.logo || null,
    awayLogo: f.teams.away.logo || null,
    startsAt: new Date(start).toISOString(),
    status: status || 'upcoming',
    period: f.fixture.status.short,
    minute: status === 'live' ? (f.fixture.status.elapsed ?? null) : null,
    scoreHome: status === 'upcoming' || status === null ? null : (f.goals.home ?? 0),
    scoreAway: status === 'upcoming' || status === null ? null : (f.goals.away ?? 0),
    syncHidden: hidden,
  }
}

const same = (a: unknown, b: unknown) => (a ?? null) === (b ?? null) || (typeof a === 'string' && typeof b === 'string' && Date.parse(a) === Date.parse(b))

/** Writes what changed; returns how many matches changed. */
export async function upsert(payload: Payload, fixtures: ApiFixture[], cfg: Settings, opts: { createHidden?: boolean } = {}): Promise<number> {
  if (!fixtures.length) return 0
  const ids = fixtures.map((f) => f.fixture.id)
  const found = await payload.find({ collection: 'matches', where: { apiId: { in: ids } }, pagination: false, depth: 0, overrideAccess: true, select: { details: false } })
  const byApi = new Map(found.docs.map((d) => [Number(d.apiId), d]))
  let changed = 0
  for (const f of fixtures) {
    const data = fixtureData(f, cfg)
    if (!data.syncHidden || S.track.has(f.fixture.id)) S.track.set(f.fixture.id, { status: data.status, start: f.fixture.timestamp * 1000, league: f.league.id, hidden: data.syncHidden, score: `${f.goals.home ?? '-'}:${f.goals.away ?? '-'}` })   // (old days fetched for the history: not followed live)
    const doc = byApi.get(f.fixture.id) as Record<string, unknown> | undefined
    if (doc) {
      const diff = Object.fromEntries(Object.entries(data).filter(([k, v]) => !same(doc[k], v)))
      if (!Object.keys(diff).length) continue
      if (data.status !== 'upcoming' && doc.status === 'upcoming') Object.assign(diff, {   // pre-match odds are stale once it starts (kept as preOdds…)
        oddsHome: null, oddsDraw: null, oddsAway: null,
        preOddsHome: doc.preOddsHome ?? doc.oddsHome ?? null, preOddsDraw: doc.preOddsDraw ?? doc.oddsDraw ?? null, preOddsAway: doc.preOddsAway ?? doc.oddsAway ?? null,
      })
      await payload.update({ collection: 'matches', id: String(doc.id), data: diff, overrideAccess: true, context: CTX })
      changed++
    } else if (!data.syncHidden || (opts.createHidden && data.status === 'ft')) {   // (history: finished matches are saved straight off the board)
      await payload.create({ collection: 'matches', data: { ...data, sport: 'football', source: 'api', apiId: f.fixture.id, active: true, order: 0 }, overrideAccess: true, context: CTX })
      changed++
    }
  }
  return changed
}

/** API matches that shouldn't be on the board any more (not in the latest fetch: league no longer followed, moved out of the window…). */
async function hideMissing(payload: Payload, keep: Set<number>): Promise<number> {
  const vis = await payload.find({ collection: 'matches', where: { and: [{ source: { equals: 'api' } }, { syncHidden: { not_equals: true } }] }, pagination: false, depth: 0, overrideAccess: true, select: { apiId: true } })
  let n = 0
  for (const d of vis.docs) {
    if (keep.has(Number(d.apiId))) continue
    await payload.update({ collection: 'matches', id: String(d.id), data: { syncHidden: true }, overrideAccess: true, context: CTX })
    S.track.delete(Number(d.apiId))
    n++
  }
  return n
}

async function setOdds(payload: Payload, odds: Map<number, ReturnType<typeof oneXTwo>>, onlyStatus: 'upcoming' | 'live'): Promise<number> {
  if (!odds.size) return 0
  const found = await payload.find({ collection: 'matches', where: { and: [{ apiId: { in: [...odds.keys()] } }, { status: { equals: onlyStatus } }] }, pagination: false, depth: 0, overrideAccess: true, select: { details: false } })
  let n = 0
  for (const d of found.docs) {
    const o = odds.get(Number(d.apiId))
    if (!o || (o.oddsHome == null && o.oddsAway == null)) continue
    if (same(d.oddsHome, o.oddsHome) && same(d.oddsDraw, o.oddsDraw) && same(d.oddsAway, o.oddsAway)) continue
    // before kick-off they are also the "pre-match odds", kept once it starts
    const data = onlyStatus === 'upcoming' ? { ...o, preOddsHome: o.oddsHome, preOddsDraw: o.oddsDraw, preOddsAway: o.oddsAway } : o
    await payload.update({ collection: 'matches', id: String(d.id), data, overrideAccess: true, context: CTX })
    n++
  }
  return n
}

/* ---------- the steps ---------- */
async function refreshFixtures(payload: Payload, cfg: Settings): Promise<number> {
  const follow = new Set(cfg.leagues.map((l) => l.leagueId))
  const all: ApiFixture[] = []
  // Free plans only answer yesterday → tomorrow ("try from … to …"): economy mode stops at tomorrow
  const last = economyPlan() ? Math.min(cfg.daysAhead, 1) : cfg.daysAhead
  let failed: unknown = null
  for (let d = -1; d <= last; d++) {
    try {
      const { response } = await footballGet<ApiFixture>('/fixtures', { date: day(d), timezone: 'UTC' })
      all.push(...response.filter((f) => follow.has(f.league.id)))
    } catch (e) {
      if (e instanceof FootballBusy) throw e
      failed = failed || e   // keep the days that worked
    }
  }
  const keep = new Set(all.filter((f) => !fixtureData(f, cfg).syncHidden).map((f) => f.fixture.id))
  // a day missing from this fetch: don't take its matches off the board on that basis
  const n = (await upsert(payload, all, cfg)) + (failed ? 0 : await hideMissing(payload, keep))
  if (failed) throw Object.assign(failed instanceof Error ? failed : new Error(String(failed)), { changed: n })   // (what was saved still gets broadcast)
  return n
}

/** Something is on, or about to start (kick-off within a minute, or started up to 3 h ago without a score yet). */
function liveWindow() {
  const now = Date.now()
  for (const t of S.track.values()) {
    if (t.hidden) continue
    if (t.status === 'live') return true
    if (t.status === 'upcoming' && t.start <= now + 60e3 && t.start >= now - 3 * 3600e3) return true
  }
  return false
}

async function refreshLive(payload: Payload, cfg: Settings): Promise<number> {
  const ids = cfg.leagues.map((l) => l.leagueId).join('-')
  const { response } = await footballGet<ApiFixture>('/fixtures', { live: ids, timezone: 'UTC' })
  const before = new Map(response.map((f) => [f.fixture.id, S.track.get(f.fixture.id)?.score]))
  let n = await upsert(payload, response, cfg)
  // matches we had as live that left the live list (finished, interrupted…): fetch them for their final state
  const seen = new Set(response.map((f) => f.fixture.id))
  const gone = [...S.track.entries()].filter(([id, t]) => t.status === 'live' && !t.hidden && !seen.has(id)).map(([id]) => id)
  const finals: ApiFixture[] = []
  for (let i = 0; i < gone.length; i += 20) {
    const { response: r } = await footballGet<ApiFixture>('/fixtures', { ids: gone.slice(i, i + 20).join('-'), timezone: 'UTC' })
    n += await upsert(payload, r, cfg)
    finals.push(...r)   // (answers by id carry the events: the last goals / cards are posted too)
  }
  try {
    const ready = cfg.matchEvents ? await withEvents(response, finals, before) : finals
    n += await saveDetails(payload, ready)   // statistics, line-ups… (answers by id carry them)
    if (cfg.matchEvents) n += await syncMatchEvents(payload, ready)
  } catch (e) { throw Object.assign(e instanceof Error ? e : new Error(String(e)), { changed: n }) }
  return n
}

/** The live matches with their events (goals and cards → chat rooms, src/football/events.ts), plus the finished ones. */
async function withEvents(live: ApiFixture[], finals: ApiFixture[], before: Map<number, string | undefined>) {
  const ready = [...live.filter((f) => Array.isArray(f.events)), ...finals]
  // the live list didn't carry them: ask by id, 20 matches a call (economy: only matches whose score just changed)
  let need = live.filter((f) => !Array.isArray(f.events))
  if (economyPlan()) need = need.filter((f) => before.get(f.fixture.id) !== S.track.get(f.fixture.id)?.score)
  try {
    for (let i = 0; i < need.length; i += 20) {
      const { response } = await footballGet<ApiFixture>('/fixtures', { ids: need.slice(i, i + 20).map((f) => f.fixture.id).join('-'), timezone: 'UTC' })
      ready.push(...response)
    }
  } catch (e) {
    if (!(e instanceof FootballBusy)) throw e   // per-minute limit: post what we have, the rest next pass
  }
  return ready
}


/** Pre-match odds, match by match (soonest first), a few per pass; each match again after `every('odds')`. */
async function refreshOdds(payload: Payload, cfg: Settings): Promise<{ changed: number; done: boolean }> {
  if (!cfg.bookmakerId) return { changed: 0, done: true }
  const due = [...S.track.entries()]
    .filter(([, t]) => t.status === 'upcoming' && !t.hidden && t.start > Date.now())
    .sort((a, b) => a[1].start - b[1].start)
    .slice(0, ODDS_MAX_MATCHES())
    .filter(([id]) => Date.now() - (S.oddsAt.get(id) || 0) >= every('odds'))
  const map = new Map<number, ReturnType<typeof oneXTwo>>()
  for (const [id] of due.slice(0, ODDS_PER_PASS())) {
    const { response } = await footballGet<ApiOdds>('/odds', { fixture: id, bookmaker: cfg.bookmakerId, bet: 1 })
    S.oddsAt.set(id, Date.now())
    const bet = response[0]?.bookmakers.find((b) => b.id === cfg.bookmakerId)?.bets.find((b) => b.id === 1)
    if (bet) map.set(id, oneXTwo(bet.values))
  }
  return { changed: await setOdds(payload, map, 'upcoming'), done: due.length <= ODDS_PER_PASS() }
}

async function refreshLiveOdds(payload: Payload, cfg: Settings): Promise<number> {
  const leagues = new Set([...S.track.values()].filter((t) => t.status === 'live' && !t.hidden).map((t) => t.league))
  const map = new Map<number, ReturnType<typeof oneXTwo>>()
  for (const league of leagues) {
    const { response } = await footballGet<ApiLiveOdds>('/odds/live', { league })
    for (const r of response) {
      const bet = r.odds.find((b) => /^(fulltime result|match winner|1x2)$/i.test(b.name))
      if (bet) map.set(r.fixture.id, oneXTwo(bet.values))
    }
  }
  return setOdds(payload, map, 'live')
}

/* ---------- the loop ---------- */
async function hideAll(payload: Payload): Promise<number> {
  const r = await payload.update({ collection: 'matches', where: { and: [{ source: { equals: 'api' } }, { syncHidden: { not_equals: true } }] }, data: { syncHidden: true }, overrideAccess: true, context: CTX })
  S.track.clear()
  return r.docs.length
}

const due = (k: Step, ms = every(k)) => Date.now() - S.last[k] >= ms

async function pass(payload: Payload, force = false) {
  const cfg = await settings(payload)
  const on = !!footballKey() && cfg.enabled && cfg.leagues.length > 0
  let changed = 0
  if (!on) {
    if (S.wasOn !== false) changed += await hideAll(payload)   // switched off: the API matches leave the board (kept in the database)
    S.wasOn = false
    if (changed) await broadcastMatches(payload)
    return
  }
  if (S.wasOn !== true || force) { S.last = { fixtures: 0, live: 0, odds: 0, liveOdds: 0, account: S.last.account }; if (force) S.oddsAt.clear() }
  S.wasOn = true
  S.lastRun = Date.now()
  const errors: string[] = []
  // each step on its own: one refused call (plan, network…) doesn't stop the others
  const step = async (k: Step, fn: () => Promise<number | void>) => {
    try { const n = await fn(); if (typeof n === 'number') changed += n }
    catch (e) {
      if (e instanceof FootballBusy) { S.last[k] = 0; return }   // per-minute limit: try again next pass
      changed += Number((e as { changed?: number }).changed) || 0
      errors.push(e instanceof Error ? e.message : String(e))
    }
  }
  try {
    if (due('account') || QUOTA.dayLimit == null) { S.last.account = Date.now(); await step('account', async () => { await footballAccount() }) }
    if (exhausted() && !force) return   // quota nearly gone: wait for tomorrow (the account check above notices the reset)
    if (S.pausedUntil > Date.now() && !force) return   // the account was refused (suspended, wrong key…): wait
    if (due('fixtures')) { S.last.fixtures = Date.now(); await step('fixtures', () => refreshFixtures(payload, cfg)) }   // (not "also whenever nothing is tracked": with failing calls that retried every 15 s)
    if (liveWindow() && due('live', low() ? Math.max(every('live'), 120e3) : every('live'))) { S.last.live = Date.now(); await step('live', () => refreshLive(payload, cfg)) }
    if (!low() && cfg.bookmakerId && due('odds', 60e3)) {   // a few matches a minute until all are fresh
      await step('odds', async () => { const r = await refreshOdds(payload, cfg); S.last.odds = Date.now(); return r.changed })
    }
    if (!low() && every('liveOdds') !== Infinity && [...S.track.values()].some((t) => t.status === 'live' && !t.hidden) && due('liveOdds')) { S.last.liveOdds = Date.now(); await step('liveOdds', () => refreshLiveOdds(payload, cfg)) }
    if (errors.length) {
      S.lastError = [...new Set(errors)].join(' · ')
      if (/suspend|application key|token|subscription|access/i.test(S.lastError)) S.pausedUntil = Date.now() + 3600e3   // refused account: try again in an hour (Sync now still tries at once)
      S.lastErrorAt = Date.now()
      payload.logger.warn(`[football] ${S.lastError}`)
    } else {
      S.lastOk = Date.now()
      S.lastError = null
    }
  } finally {
    if (changed) await broadcastMatches(payload)
  }
}

let lastForced = 0
async function guarded(payload: Payload, force = false) {
  // several processes: one leads (kept while it renews, also during a long pass); another takes over 60 s after it stops
  if (!(await holdLock('football', 60_000))) return false
  if (S.running) return true
  S.running = true
  const at = Date.now()
  try { await pass(payload, force) } catch (e) { payload.logger.error({ err: e, msg: '[football] sync pass failed' }) } finally { S.running = false }
  if (force) lastForced = at
  if (clusterOn()) await sharedSet('football', JSON.stringify({ forced: lastForced, status: localStatus() }), 120_000)
  return true
}

/** Start once per server process (payload onInit). Doesn't keep scripts (seed…) alive. */
// the timer calls whatever version of the code is current (a reload in development replaces it; the timer stays)
const G = globalThis as unknown as { __ocFootballPass?: typeof guarded }
G.__ocFootballPass = guarded
export function startFootballSync(payload: Payload) {
  onCluster('footballNow', () => { void forceHere(payload) })   // Sync now, pressed in another process
  if (S.timer || process.env.OC_FOOTBALL_SYNC === 'false') return
  S.timer = setInterval(() => { void G.__ocFootballPass?.(payload) }, TICK)
  S.timer.unref?.()
  setTimeout(() => { void G.__ocFootballPass?.(payload) }, 5_000).unref?.()
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms))
async function forceHere(payload: Payload) {
  for (let i = 0; S.running && i < 100; i++) await sleep(200)
  return guarded(payload, true)
}
/** Back office "Sync now": everything due at once. */
export async function syncFootballNow(payload: Payload) {
  const asked = Date.now()
  if (!(await forceHere(payload))) {
    publish('footballNow', null)   // another process leads: it does it, we wait for its result
    for (let i = 0; i < 50; i++) {
      await sleep(500)
      const s = await sharedGet('football')
      if (s && (JSON.parse(s) as { forced: number }).forced >= asked) break
    }
  }
  return footballStatus()
}

/** The leading process's status (its own memory when there is only one process). */
export async function footballStatus(): Promise<FootballStatus> {
  const s = await sharedGet('football')
  return s ? (JSON.parse(s) as { status: FootballStatus }).status : localStatus()
}

function localStatus(): FootballStatus {
  const tracked = [...S.track.values()].filter((t) => !t.hidden)
  return {
    hasKey: !!footballKey(), running: !!S.timer, lastRun: S.lastRun, lastOk: S.lastOk, lastError: S.lastError, lastErrorAt: S.lastErrorAt,
    tracked: tracked.length, live: tracked.filter((t) => t.status === 'live').length, quota: { ...QUOTA }, economy: economyPlan(),
  }
}
