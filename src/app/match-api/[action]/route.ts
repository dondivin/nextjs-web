import { getPayload } from 'payload'
import config from '@payload-config'
import { onBoard, toEngineMatch } from '@/chat/data'
import { clearFacets, facetChoices, historyFacets, matchHistory, type HistoryStatus } from '@/football/history'
import { matchDetails, olderResults } from '@/football/ondemand'

export const dynamic = 'force-dynamic'
export const runtime = 'nodejs'

/*
 * Public, read-only match data for the site's All matches / Results page (engine.ts "All matches page").
 *   GET /match-api/list?status=ft&sport=&country=&league=&q=&page=1&limit=24   → a page of matches + filter choices
 *       finished matches: a page that isn't full asks API-Football for older days first (src/football/ondemand.ts);
 *       `more`: there may be more (another stored page, or older days to fetch)
 *   GET /match-api/detail?id=…   → one match with its full details (fetched from API-Football the first time)
 * Only matches switched on by the team. Short shared cache: many visitors, same answers.
 */
const STATUSES: HistoryStatus[] = ['all', 'ft', 'live', 'upcoming']
const json = (body: unknown, status = 200, cache = 'public, max-age=15, s-maxage=30') =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': cache, 'x-content-type-options': 'nosniff' } })

export async function GET(req: Request, { params }: { params: Promise<{ action: string }> }) {
  const { action } = await params
  const u = new URL(req.url).searchParams
  const str = (k: string, max = 80) => (u.get(k) || '').slice(0, max).trim()
  try {
    const payload = await getPayload({ config })
    if (action === 'list') {
      const status = (STATUSES.includes(str('status') as HistoryStatus) ? str('status') : 'ft') as HistoryStatus
      const f = { status, sport: str('sport', 20), country: str('country'), league: str('league', 120), q: str('q'), page: Number(u.get('page')) || 1, limit: Number(u.get('limit')) || 24 }
      let res = await matchHistory(payload, f), end = status !== 'ft'
      // the stored history runs out on this page: older days from API-Football (up to 3 per request), then again
      if (status === 'ft' && res.docs.length < res.limit) {
        const r = await olderResults(payload, 3)
        end = r.end
        if (r.added) { clearFacets(); res = await matchHistory(payload, f) }
      }
      const facets = await historyFacets(payload, status)
      return json({
        items: res.docs.map((d) => ({ ...toEngineMatch(d), ...(onBoard(d) ? { on: 1 } : {}) })),
        total: res.totalDocs, page: res.page || 1, pages: res.totalPages, more: (res.page || 1) < res.totalPages || !end,
        choices: facetChoices(facets, { sport: f.sport, country: f.country }),
      }, 200, res.docs.length < res.limit ? 'no-store' : undefined)   // a page that isn't full yet grows with older days: not cached
    }
    if (action === 'detail') {
      const id = str('id', 40)
      if (!/^[a-f0-9]{24}$/i.test(id)) return json({ error: 'not found' }, 404)
      let d = await payload.findByID({ collection: 'matches', id, depth: 0, overrideAccess: true, disableErrors: true })
      if (!d || !d.active) return json({ error: 'not found' }, 404)
      // not stored yet (or live): ask API-Football once, the next visitor gets it from the database
      if (await matchDetails(payload, d)) d = (await payload.findByID({ collection: 'matches', id, depth: 0, overrideAccess: true, disableErrors: true })) || d
      return json({ m: { ...toEngineMatch(d), ...(onBoard(d) ? { on: 1 } : {}) }, details: d.details || null }, 200, d.status === 'live' ? 'public, max-age=10, s-maxage=15' : 'public, max-age=60, s-maxage=120')
    }
    return json({ error: 'unknown' }, 404)
  } catch (e) {
    console.error('[match-api]', e)
    return json({ error: 'unavailable' }, 503, 'no-store')
  }
}
