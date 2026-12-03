/*
 * API-Football v3 client (https://www.api-football.com/documentation-v3), server only.
 * Key: API_FOOTBALL_KEY in .env (direct api-sports.io subscription). Every answer has the shape
 * {errors, results, paging: {current, total}, response: [...]}; errors come back with status 200 and a non-empty `errors`.
 * The daily / per-minute quota is read from each answer's headers and kept in QUOTA (shown in the back office).
 */
const BASE = process.env.API_FOOTBALL_URL || 'https://v3.football.api-sports.io'

export const footballKey = () => (process.env.API_FOOTBALL_KEY || '').trim()

export type Quota = { plan: string | null; planEnd: string | null; dayLimit: number | null; dayLeft: number | null; minuteLeft: number | null; at: number | null; calls: number; day: string }
const g = globalThis as unknown as { __ocFootballQuota?: Quota }
export const QUOTA: Quota = g.__ocFootballQuota || (g.__ocFootballQuota = { plan: null, planEnd: null, dayLimit: null, dayLeft: null, minuteLeft: null, at: null, calls: 0, day: '' })
/** Plans with ~100 calls a day (Free): the sync runs in economy mode. */
export const economyPlan = () => QUOTA.dayLimit != null && QUOTA.dayLimit <= 150

export class FootballError extends Error {}
/** The per-minute limit is used up (Free: 10 a minute): not an error, the next pass carries on. */
export class FootballBusy extends Error {}

type Envelope<T> = { errors?: unknown; results?: number; paging?: { current: number; total: number }; response?: T[] }

const num = (v: string | null) => (v == null || v === '' || Number.isNaN(Number(v)) ? null : Number(v))

/** One GET. Throws FootballError with the API's own message (bad key, plan limits, wrong parameter…). */
export async function footballGet<T>(path: string, params: Record<string, string | number | undefined> = {}): Promise<{ response: T[]; paging: { current: number; total: number } }> {
  const key = footballKey()
  if (!key) throw new FootballError('API_FOOTBALL_KEY is not set on the server')
  if (QUOTA.minuteLeft != null && QUOTA.minuteLeft <= 0 && QUOTA.at && Date.now() - QUOTA.at < 60e3) throw new FootballBusy('per-minute limit')
  const url = new URL(BASE + path)
  for (const [k, v] of Object.entries(params)) if (v !== undefined && v !== '') url.searchParams.set(k, String(v))
  const res = await fetch(url, { headers: { 'x-apisports-key': key }, cache: 'no-store', signal: AbortSignal.timeout(20_000) })
  // quota bookkeeping (UTC day)
  const today = new Date().toISOString().slice(0, 10)
  if (QUOTA.day !== today) { QUOTA.day = today; QUOTA.calls = 0 }
  QUOTA.calls++
  QUOTA.at = Date.now()
  const dl = num(res.headers.get('x-ratelimit-requests-limit')), dr = num(res.headers.get('x-ratelimit-requests-remaining')), mr = num(res.headers.get('x-ratelimit-remaining'))
  if (dl != null) QUOTA.dayLimit = dl
  if (dr != null) QUOTA.dayLeft = dr
  if (mr != null) QUOTA.minuteLeft = mr
  if (res.status === 429) { QUOTA.minuteLeft = 0; throw new FootballBusy('rate limited') }
  if (!res.ok) throw new FootballError(`API-Football answered ${res.status} on ${path}`)
  const body = (await res.json()) as Envelope<T>
  const errs = body.errors
  const msg = Array.isArray(errs) ? errs.join(' · ') : errs && typeof errs === 'object' ? Object.values(errs as Record<string, string>).join(' · ') : ''
  if (msg) throw new FootballError(msg)
  return { response: body.response || [], paging: body.paging || { current: 1, total: 1 } }
}

/** The account: plan and today's calls (this call doesn't count against the quota). */
export async function footballAccount() {
  const key = footballKey()
  if (!key) throw new FootballError('API_FOOTBALL_KEY is not set on the server')
  const res = await fetch(BASE + '/status', { headers: { 'x-apisports-key': key }, cache: 'no-store', signal: AbortSignal.timeout(20_000) })
  const body = (await res.json()) as { errors?: unknown; response?: { subscription?: { plan?: string; end?: string }; requests?: { current?: number; limit_day?: number } } | unknown[] }
  const errs = body.errors
  const msg = Array.isArray(errs) ? errs.join(' · ') : errs && typeof errs === 'object' ? Object.values(errs as Record<string, string>).join(' · ') : ''
  if (msg) throw new FootballError(msg)
  const r = body.response && !Array.isArray(body.response) ? body.response : {}
  const today = new Date().toISOString().slice(0, 10)
  if (QUOTA.day !== today) { QUOTA.day = today; QUOTA.calls = 0 }
  QUOTA.plan = r.subscription?.plan || null
  QUOTA.planEnd = r.subscription?.end || null
  if (r.requests?.limit_day != null) QUOTA.dayLimit = r.requests.limit_day
  if (r.requests?.limit_day != null && r.requests.current != null) QUOTA.dayLeft = Math.max(0, r.requests.limit_day - r.requests.current)
  return { ...QUOTA }
}

/** All pages of a paginated endpoint (odds), at most `maxPages`. */
export async function footballGetAll<T>(path: string, params: Record<string, string | number | undefined>, maxPages = 10): Promise<T[]> {
  const first = await footballGet<T>(path, params)
  const out = [...first.response]
  for (let p = 2; p <= Math.min(first.paging.total || 1, maxPages); p++) out.push(...(await footballGet<T>(path, { ...params, page: p })).response)
  return out
}

/* ---------- the parts of the answers we use ---------- */
export type ApiFixture = {
  fixture: { id: number; date: string; timestamp: number; status: { short: string; elapsed: number | null; extra?: number | null }; referee?: string | null; venue?: { name: string | null; city: string | null } }
  league: { id: number; name: string; country: string; logo: string; season: number; round?: string }
  teams: { home: { id: number; name: string; logo: string }; away: { id: number; name: string; logo: string } }
  goals: { home: number | null; away: number | null }
  events?: ApiEvent[]   // only in answers by id / ids (and, depending on the plan, in the live list)
  score?: { halftime: ApiPair; fulltime: ApiPair; extratime: ApiPair; penalty: ApiPair }
  // answers by id / ids only (src/football/details.ts):
  statistics?: { team: { id: number }; statistics: { type: string; value: number | string | null }[] }[]
  lineups?: { team: { id: number }; formation: string | null; coach: { name: string | null } | null; startXI: ApiLineupPlayer[]; substitutes: ApiLineupPlayer[] }[]
  players?: { team: { id: number }; players: { player: { id: number }; statistics: { games?: { minutes?: number | null; rating?: string | null; captain?: boolean }; goals?: { total?: number | null; assists?: number | null }; cards?: { yellow?: number | null; red?: number | null } }[] }[] }[]
}
type ApiPair = { home: number | null; away: number | null }
type ApiLineupPlayer = { player: { id: number | null; name: string; number: number | null; pos: string | null } }
export type ApiEvent = {
  time: { elapsed: number | null; extra: number | null }
  team: { id: number; name: string }
  player: { id: number | null; name: string | null }
  assist: { id: number | null; name: string | null }
  type: string      // Goal · Card · subst · Var
  detail: string    // Normal Goal · Own Goal · Penalty · Missed Penalty · Yellow Card · Red Card · Second Yellow card…
  comments: string | null
}
export type ApiLeague = { league: { id: number; name: string; type: string; logo: string }; country: { name: string; flag: string | null }; seasons: { year: number; current: boolean }[] }
export type ApiBetValue = { value: string; odd: string; suspended?: boolean }
export type ApiOdds = { fixture: { id: number }; bookmakers: { id: number; name: string; bets: { id: number; name: string; values: ApiBetValue[] }[] }[] }
export type ApiLiveOdds = { fixture: { id: number }; odds: { id: number; name: string; values: ApiBetValue[] }[] }

/* Status codes → the board's three states. Postponed / cancelled / abandoned… → off the board. */
const LIVE = new Set(['1H', 'HT', '2H', 'ET', 'BT', 'P', 'SUSP', 'INT', 'LIVE'])
const DONE = new Set(['FT', 'AET', 'PEN'])
export function boardStatus(short: string): 'upcoming' | 'live' | 'ft' | null {
  if (LIVE.has(short)) return 'live'
  if (DONE.has(short)) return 'ft'
  if (short === 'NS' || short === 'TBD') return 'upcoming'
  return null   // PST, CANC, ABD, AWD, WO
}

/** 1 · X · 2 from a bet's values ("Home" / "Draw" / "Away"; suspended prices are skipped). */
export function oneXTwo(values: ApiBetValue[] | undefined) {
  const pick = (v: string) => {
    const x = (values || []).find((o) => o.value === v && !o.suspended)
    const n = x ? Number(x.odd) : NaN
    return Number.isFinite(n) && n >= 1 ? Math.round(n * 100) / 100 : null
  }
  return { oddsHome: pick('Home'), oddsDraw: pick('Draw'), oddsAway: pick('Away') }
}
