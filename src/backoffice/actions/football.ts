'use server'
import { revalidatePath } from 'next/cache'
import { actionUser, payloadClient, run } from '@/backoffice/lib/server'
import { footballSchema, type FootballForm } from '@/backoffice/lib/forms'
import { footballGet, type ApiLeague } from '@/football/api'
import { footballStatus, syncFootballNow } from '@/football/sync'
import { matchDetails, olderResults } from '@/football/ondemand'
import { clearFacets } from '@/football/history'

/* API-Football settings (back office → Matches). Lists from the API are kept a day in memory: picking leagues
   or a bookmaker costs one call per day, not one per keystroke. */
type Cache<T> = { at: number; data: T } | undefined
const g = globalThis as unknown as { __ocFbLeagues?: Cache<LeagueOption[]>; __ocFbBooks?: Cache<{ id: number; name: string }[]> }
const DAY = 24 * 3600e3

export type LeagueOption = { leagueId: number; name: string; country: string; logo: string; type: string; season: number }

async function allLeagues(): Promise<LeagueOption[]> {
  if (g.__ocFbLeagues && Date.now() - g.__ocFbLeagues.at < DAY) return g.__ocFbLeagues.data
  const { response } = await footballGet<ApiLeague>('/leagues', { current: 'true' })
  const data = response
    .filter((r) => r.league?.id && typeof r.league.name === 'string' && r.league.name.trim())   // (same care as bookmakers: no nameless entries)
    .map((r) => ({ leagueId: r.league.id, name: r.league.name, country: r.country?.name || '', logo: r.league.logo, type: r.league.type, season: r.seasons.find((s) => s.current)?.year || r.seasons[r.seasons.length - 1]?.year || new Date().getFullYear() }))
  g.__ocFbLeagues = { at: Date.now(), data }
  return data
}

const fold = (s: string) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase()

/** Competitions matching a name or a country ("premier", "france", "champions"…), best matches first. */
export async function searchLeagues(q: string) {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const words = fold(q.trim()).split(/\s+/).filter(Boolean)
    if (!words.length) return [] as LeagueOption[]
    const list = await allLeagues()
    return list
      .filter((l) => { const hay = fold(`${l.name} ${l.country}`); return words.every((w) => hay.includes(w)) })
      .sort((a, b) => Number(fold(b.name).startsWith(words[0])) - Number(fold(a.name).startsWith(words[0])) || a.leagueId - b.leagueId)
      .slice(0, 25)
  })
}

/** Bookmakers API-Football has odds for. */
export async function listBookmakers() {
  return run(async () => {
    await actionUser('editor', 'moderator')
    if (g.__ocFbBooks && Date.now() - g.__ocFbBooks.at < DAY) return g.__ocFbBooks.data
    const { response } = await footballGet<{ id: number; name: string }>('/odds/bookmakers')
    // the API lists some bookmakers without a name (e.g. id 37): not offered
    const data = response.filter((b) => b.id && typeof b.name === 'string' && b.name.trim()).map((b) => ({ id: b.id, name: b.name.trim() })).sort((a, b) => a.name.localeCompare(b.name))
    g.__ocFbBooks = { at: Date.now(), data }
    return data
  })
}

export async function saveFootballSettings(input: FootballForm) {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const d = footballSchema.parse(input)
    const payload = await payloadClient()
    await payload.updateGlobal({ slug: 'football-settings', data: d, overrideAccess: true })
    // apply at once (new leagues fetched, removed ones leave the board) instead of waiting for the next pass
    const status = await syncFootballNow(payload)
    revalidatePath('/admin', 'layout')
    return status
  })
}

export async function syncFootball() {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const payload = await payloadClient()
    const status = await syncFootballNow(payload)
    revalidatePath('/admin', 'layout')
    return status
  })
}

export async function getFootballStatus() {
  return run(async () => {
    await actionUser('editor', 'moderator')
    return footballStatus()
  })
}

/** Matches → History: the next older days from API-Football (finished matches of the followed competitions). */
export async function fetchOlderResults() {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const payload = await payloadClient()
    const r = await olderResults(payload, 3)
    if (r.added) clearFacets()
    const s = await payload.findGlobal({ slug: 'football-settings', depth: 0, overrideAccess: true })
    revalidatePath('/admin/matches/history')
    return { ...r, from: s.historyFrom || null }
  })
}

/** A match's page: fetch its statistics / line-ups / timeline again now. */
export async function refreshMatchDetails(id: string) {
  return run(async () => {
    await actionUser('editor', 'moderator')
    const payload = await payloadClient()
    const d = await payload.findByID({ collection: 'matches', id, depth: 0, overrideAccess: true, select: { details: false } })
    if (d.source !== 'api' || !d.apiId) throw new Error('Only API-Football matches have statistics.')
    const ok = await matchDetails(payload, d, true)
    if (!ok) throw new Error('API-Football did not answer (daily quota low, too many calls this minute, or the key is missing). Try again in a minute.')
    revalidatePath(`/admin/matches/${id}`)
    return true
  })
}
