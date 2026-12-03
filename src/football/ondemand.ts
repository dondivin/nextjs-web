import type { Payload } from 'payload'
import { FootballBusy, footballGet, footballKey, type ApiFixture } from './api'
import { saveDetails } from './details'
import { low, settings, upsert } from './sync'

/*
 * API-Football called only when someone needs something we don't have yet. The database is the cache:
 *   matchDetails   a match's statistics / line-ups / timeline, opened and not stored (or stale while it's live)
 *                  → /fixtures?id=…  (1 call), saved on the match: the next visitor gets it from the database
 *   olderResults   the history ran out (the visitor asks for the next page, or a page isn't full)
 *                  → /fixtures?date=<the day before the oldest one we have> (1 call a day, every followed competition),
 *                  at most 3 days per request; the cursor (football-settings.historyFrom) moves back one day each time
 * Guards (visitors trigger these): 20 calls a minute for the whole site, nothing when the day's quota is low or no
 * key / sync off, one call at a time per match / for the history (others wait for its answer).
 */

const BUDGET = 20
const g = globalThis as unknown as { __ocOnDemand?: { minute: number; used: number; inflight: Map<string, Promise<unknown>> } }
const D = g.__ocOnDemand || (g.__ocOnDemand = { minute: 0, used: 0, inflight: new Map() })

function take(): boolean {
  const m = Math.floor(Date.now() / 60e3)
  if (D.minute !== m) { D.minute = m; D.used = 0 }
  if (!footballKey() || low() || D.used >= BUDGET) return false
  D.used++
  return true
}
/** The same work asked twice at once runs once. */
function once<T>(key: string, fn: () => Promise<T>): Promise<T> {
  const running = D.inflight.get(key) as Promise<T> | undefined
  if (running) return running
  const p = fn().finally(() => D.inflight.delete(key))
  D.inflight.set(key, p)
  return p
}

type Doc = { id: string | number; source?: string | null; apiId?: number | null; status?: string | null; startsAt?: string | null; detailsAt?: string | null }

/** Should we ask API-Football for this match's details now? */
export function detailsStale(d: Doc): boolean {
  if (d.source !== 'api' || !d.apiId) return false
  const age = d.detailsAt ? Date.now() - Date.parse(d.detailsAt) : Infinity
  const start = d.startsAt ? Date.parse(d.startsAt) : 0
  if (d.status === 'live') return age > 60e3                                   // live: a minute old at most
  if (d.status === 'ft') return !d.detailsAt || (Date.parse(d.detailsAt) < start + 3 * 3600e3 && age > 10 * 60e3)   // final numbers settle a while after the whistle
  return start - Date.now() < 3600e3 && age > 10 * 60e3                         // line-ups ~40 min before kick-off
}

/** Fetch and save one match's details if they are missing / stale (`force`: the team's "Refresh"). True when something was saved. */
export async function matchDetails(payload: Payload, d: Doc, force = false): Promise<boolean> {
  if (!(force && d.source === 'api' && d.apiId) && !detailsStale(d)) return false
  return once('m' + d.apiId, async () => {
    if (!take()) return false
    try {
      const { response } = await footballGet<ApiFixture>('/fixtures', { id: d.apiId!, timezone: 'UTC' })
      if (!response.length) return false
      const cfg = await settings(payload)
      await upsert(payload, response, cfg)   // its score / status too
      // nothing new in the answer: still mark it fetched (no new call for every visitor)
      if (!(await saveDetails(payload, response))) await payload.update({ collection: 'matches', id: String(d.id), data: { detailsAt: new Date().toISOString() }, overrideAccess: true, context: { footballSync: true } })
      return true
    } catch (e) {
      if (!(e instanceof FootballBusy)) payload.logger.warn(`[football] details on demand: ${e instanceof Error ? e.message : e}`)
      return false
    }
  })
}

const dayStr = (t: number) => new Date(t).toISOString().slice(0, 10)
const MAX_BACK_DAYS = 400   // about a season and a bit

/**
 * Older finished matches for the history: up to `days` days before the oldest day already fetched.
 * Returns how many matches were added / updated, and `end` when there is nothing older to get.
 */
export async function olderResults(payload: Payload, days = 3): Promise<{ added: number; end: boolean }> {
  return once('older', async () => {
    const cfg = await settings(payload)
    if (!footballKey() || !cfg.enabled || !cfg.leagues.length) return { added: 0, end: true }
    const s = await payload.findGlobal({ slug: 'football-settings', depth: 0, overrideAccess: true })
    const leaguesKey = cfg.leagues.map((l) => l.leagueId).sort((a, b) => a - b).join('-')
    // `from` = the oldest day fetched; the sync keeps today and the days ahead, so the walk starts with yesterday.
    // Competitions changed: walk back again from there (days already stored are only refreshed).
    let from = s.historyKey === leaguesKey && s.historyFrom ? s.historyFrom : dayStr(Date.now())
    if (s.historyKey === leaguesKey && s.historyDone) return { added: 0, end: true }
    const follow = new Set(cfg.leagues.map((l) => l.leagueId))
    let added = 0, end = false
    for (let i = 0; i < days; i++) {
      const prev = dayStr(Date.parse(from + 'T00:00:00Z') - 86400e3)
      if (Date.now() - Date.parse(prev) > MAX_BACK_DAYS * 86400e3) { end = true; break }
      if (!take()) break   // budget / quota: the next request carries on
      try {
        const { response } = await footballGet<ApiFixture>('/fixtures', { date: prev, timezone: 'UTC' })
        added += await upsert(payload, response.filter((f) => follow.has(f.league.id)), cfg, { createHidden: true })
        from = prev
      } catch (e) {
        if (e instanceof FootballBusy) break
        // the plan refuses older dates ("Free plans… try from … to …"): that's the end of the history
        if (/plan|date|season|try/i.test(e instanceof Error ? e.message : '')) { end = true; break }
        payload.logger.warn(`[football] older results: ${e instanceof Error ? e.message : e}`)
        break
      }
    }
    await payload.updateGlobal({ slug: 'football-settings', data: { historyFrom: from, historyKey: leaguesKey, historyDone: end }, overrideAccess: true })
    return { added, end }
  })
}
