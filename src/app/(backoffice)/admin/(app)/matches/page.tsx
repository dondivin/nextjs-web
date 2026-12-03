import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { MatchesView, type MatchRow } from '@/backoffice/views/matches'
import { footballStatus } from '@/football/sync'

export const metadata: Metadata = { title: 'Matches' }
export const dynamic = 'force-dynamic'

export default async function MatchesPage() {
  await requireUser('editor', 'moderator')
  const payload = await payloadClient()
  const [res, fb] = await Promise.all([
    // API matches the sync has taken off the board (finished, cancelled, not followed) aren't listed
    payload.find({ collection: 'matches', where: { syncHidden: { not_equals: true } }, sort: 'order', pagination: false, depth: 0, select: { details: false } }),
    payload.findGlobal({ slug: 'football-settings', depth: 0, overrideAccess: true }),
  ])
  const rows: MatchRow[] = res.docs.map((m) => ({
    id: String(m.id),
    sport: m.sport,
    league: m.league || '',
    home: m.home,
    away: m.away,
    status: m.status,
    startsAt: m.startsAt || null,
    minute: m.minute ?? null,
    scoreHome: m.scoreHome ?? null,
    scoreAway: m.scoreAway ?? null,
    oddsHome: m.oddsHome ?? null,
    oddsDraw: m.oddsDraw ?? null,
    oddsAway: m.oddsAway ?? null,
    order: m.order ?? 0,
    active: !!m.active,
    source: m.source === 'api' ? 'api' : 'manual',
  }))
  const football = {
    enabled: !!fb.enabled,
    leagues: (fb.leagues || []).map((l) => ({ leagueId: l.leagueId, name: l.name, country: l.country || '', logo: l.logo || '', season: l.season })),
    daysAhead: fb.daysAhead ?? 2,
    keepFinishedHours: fb.keepFinishedHours ?? 3,
    bookmakerId: fb.bookmakerId ?? null,
    bookmakerName: fb.bookmakerName ?? null,
    matchEvents: fb.matchEvents !== false,
  }
  return <MatchesView rows={rows} football={football} footballStatus={await footballStatus()} />
}
