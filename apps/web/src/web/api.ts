import { cache } from 'react'
import type { Brand } from '@oddsclub/shared/brand'
import type { Language, RoomCard, SitePayload } from '@oddsclub/shared/site-types'

/*
 * The website's only way to the data: the API over HTTP (never the database). Server side only.
 * API_URL = the API server's address as this server reaches it (a private network address is best), e.g.
 * http://127.0.0.1:3001 on one VPS, http://api:3001 in Docker, https://api.oddsclub.com. Default: http://127.0.0.1:3001.
 * Each answer is fetched once per page view (React cache), however many parts of the page ask for it.
 */
export function apiBase() {
  return (process.env.API_URL || 'http://127.0.0.1:3001').replace(/\/+$/, '')
}

async function get<T>(path: string): Promise<T | null> {
  const url = apiBase() + path
  let r: Response
  try {
    r = await fetch(url, { cache: 'no-store', signal: AbortSignal.timeout(15000) })
  } catch (e) {
    throw new Error('[web] API unreachable at ' + url + ': ' + (e as Error).message)
  }
  if (r.status === 404) return null
  if (!r.ok) throw new Error('[web] API ' + r.status + ' for ' + url)
  return (await r.json()) as T
}

/** One language's page data, or null when that language isn't enabled. */
export const getSite = cache(async (locale: string) => get<SitePayload>('/site-api/site?locale=' + encodeURIComponent(locale)))

export const getLanguages = cache(async (): Promise<Language[]> => (await get<{ languages: Language[] }>('/site-api/languages'))?.languages || [])

export const getBrand = cache(async (): Promise<Brand> => (await get<{ brand: Brand }>('/site-api/brand'))!.brand)

/** The group or channel of an invite link's token, or null when the link doesn't work. */
export const getInvite = cache(async (token: string): Promise<RoomCard | null> => (await get<{ card: RoomCard | null }>('/site-api/room-card?slug=join-' + encodeURIComponent(token)))?.card || null)
