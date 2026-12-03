import type { Payload, Where } from 'payload'

/*
 * Every match ever saved (the board's + the ones the sync took off it), filtered and a page at a time.
 * Used by the public Results page (/match-api/list) and the back office (Matches → History). The board itself still
 * reads only what's on it (chat/data.ts activeMatches).
 */

export type HistoryStatus = 'all' | 'ft' | 'live' | 'upcoming' | 'off'
export type HistoryFilter = { status?: HistoryStatus; sport?: string; country?: string; league?: string; q?: string; from?: string; to?: string; page?: number; limit?: number }

/** API-Football codes of matches that won't be played as planned (they stay 'upcoming' + hidden in the database). */
export const OFF_CODES = ['PST', 'CANC', 'ABD', 'AWD', 'WO', 'SUSP', 'INT']
const visible: Where = { syncHidden: { not_equals: true } }
const day = (s?: string) => (s && /^\d{4}-\d{2}-\d{2}$/.test(s) ? s : null)

function statusWhere(status: HistoryStatus): Where {
  switch (status) {
    case 'ft': return { status: { equals: 'ft' } }
    case 'live': return { and: [{ status: { equals: 'live' } }, visible] }
    case 'upcoming': return { and: [{ status: { equals: 'upcoming' } }, visible] }
    case 'off': return { period: { in: OFF_CODES } }
    default: return { or: [{ status: { equals: 'ft' } }, { and: [{ status: { in: ['live', 'upcoming'] } }, visible] }] }
  }
}

/** The filter as a database query. `team`: the back office (also matches switched off by the team). */
export function historyWhere(f: HistoryFilter, team = false): Where {
  const and: Where[] = [statusWhere(f.status || 'all')]
  if (!team) and.push({ active: { equals: true } })
  if (f.sport && f.sport !== 'all') and.push({ sport: { equals: f.sport } })
  if (f.country) and.push({ country: { equals: f.country } })
  if (f.league) and.push({ league: { equals: f.league } })
  const from = day(f.from), to = day(f.to)
  if (from) and.push({ startsAt: { greater_than_equal: new Date(from + 'T00:00:00Z').toISOString() } })
  if (to) and.push({ startsAt: { less_than: new Date(Date.parse(to + 'T00:00:00Z') + 86400e3).toISOString() } })
  for (const w of String(f.q || '').slice(0, 80).trim().split(/\s+/).filter(Boolean).slice(0, 5)) {
    and.push({ or: [{ home: { contains: w } }, { away: { contains: w } }, { league: { contains: w } }, { country: { contains: w } }] })
  }
  return { and }
}

/** One page, newest first for results (upcoming: soonest first). Without `details` (heavy): the detail view loads them. */
export async function matchHistory(payload: Payload, f: HistoryFilter, team = false) {
  const limit = Math.max(1, Math.min(team ? 100 : 50, Number(f.limit) || 24))
  const page = Math.max(1, Math.min(500, Number(f.page) || 1))
  const soonest = f.status === 'upcoming' || f.status === 'live'
  return payload.find({
    collection: 'matches', where: historyWhere(f, team), sort: soonest ? 'startsAt' : '-startsAt', limit, page, depth: 0, overrideAccess: true,
    select: { details: false },
  })
}

/** What the filters can offer for this status (sport → country → competition), cached a minute. */
const g = globalThis as unknown as { __ocFacets?: Map<string, { at: number; v: Facets }> }
const FACETS = g.__ocFacets || (g.__ocFacets = new Map())
export type Facets = { rows: { s: string; c: string; l: string }[] }
/** After older days were added: the filters' choices may have grown. */
export function clearFacets() { FACETS.clear() }
export async function historyFacets(payload: Payload, status: HistoryStatus, team = false): Promise<Facets> {
  const key = status + (team ? ':team' : '')
  const hit = FACETS.get(key)
  if (hit && Date.now() - hit.at < 60e3) return hit.v
  const res = await payload.find({ collection: 'matches', where: historyWhere({ status }, team), pagination: false, depth: 0, overrideAccess: true, select: { sport: true, country: true, league: true } })
  const seen = new Set<string>(), rows: Facets['rows'] = []
  for (const d of res.docs) {
    const r = { s: String(d.sport || 'other'), c: String(d.country || ''), l: String(d.league || '') }
    const k = r.s + '|' + r.c + '|' + r.l
    if (!seen.has(k)) { seen.add(k); rows.push(r) }
  }
  const v = { rows }
  FACETS.set(key, { at: Date.now(), v })
  return v
}

/** Facet rows → the choices of each select, each one narrowed by the ones before it. */
export function facetChoices(f: Facets, sel: { sport?: string; country?: string }) {
  const uniq = (a: string[]) => [...new Set(a.filter(Boolean))].sort((x, y) => x.localeCompare(y))
  const bySport = f.rows.filter((r) => !sel.sport || sel.sport === 'all' || r.s === sel.sport)
  const byCountry = bySport.filter((r) => !sel.country || r.c === sel.country)
  return { sports: uniq(f.rows.map((r) => r.s)), countries: uniq(bySport.map((r) => r.c)), leagues: uniq(byCountry.map((r) => r.l)) }
}
