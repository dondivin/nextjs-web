import { getLanguages, roomCard, siteBrand, sitePayload } from '@/lib/site-data'

export const dynamic = 'force-dynamic'
export const runtime = 'nodejs'

/**
 * Public, read-only data for the website's pages (apps/web renders them on its server from these answers):
 *  GET /site-api/site?locale=fr        everything one language's page needs (404 when the language isn't enabled)
 *  GET /site-api/languages             the enabled languages, default first
 *  GET /site-api/brand                 site name, logo / icon, colours (manifest, tab icons)
 *  GET /site-api/room-card?slug=g-<id> what a public group / an invite link is: name, picture, size… (null otherwise)
 * Short cache: the website asks on every page view; changes in the back office show within seconds.
 */
export async function GET(req: Request, { params }: { params: Promise<{ action: string }> }) {
  const { action } = await params
  const q = new URL(req.url).searchParams
  try {
    if (action === 'site') {
      const data = await sitePayload(String(q.get('locale') || ''))
      return data ? json(data) : json({ error: 'Not found' }, 404)
    }
    if (action === 'brand') return json({ brand: await siteBrand() })
    if (action === 'languages') return json({ languages: await getLanguages() })
    if (action === 'room-card') return json({ card: await roomCard(String(q.get('slug') || '').slice(0, 80)) })
    return json({ error: 'Not found' }, 404)
  } catch (e) {
    console.error('[site-api] ' + action + ': ' + (e as Error).message)
    return json({ error: 'Server error' }, 500)
  }
}

function json(data: unknown, status = 200) {
  return Response.json(data, { status, headers: { 'cache-control': status === 200 ? 'public, max-age=5, stale-while-revalidate=30' : 'no-store' } })
}
