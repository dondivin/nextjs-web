import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { MatchHistoryView, type HistoryRow } from '@/backoffice/views/match-history'
import { facetChoices, historyFacets, matchHistory, type HistoryStatus } from '@/football/history'

export const metadata: Metadata = { title: 'Match history' }
export const dynamic = 'force-dynamic'

const STATUSES: HistoryStatus[] = ['all', 'ft', 'live', 'upcoming', 'off']
type Q = { q?: string; status?: string; sport?: string; country?: string; league?: string; from?: string; to?: string; page?: string }

/** Every match ever saved (also the ones the sync took off the board, and those switched off), filtered, 50 a page. */
export default async function MatchHistoryPage({ searchParams }: { searchParams: Promise<Q> }) {
  await requireUser('editor', 'moderator')
  const sp = await searchParams
  const status = (STATUSES.includes(sp.status as HistoryStatus) ? sp.status : 'all') as HistoryStatus
  const f = { status, q: (sp.q || '').slice(0, 80), sport: sp.sport || '', country: sp.country || '', league: sp.league || '', from: sp.from || '', to: sp.to || '', page: Number(sp.page) || 1, limit: 50 }
  const payload = await payloadClient()
  const [res, facets, fb] = await Promise.all([
    matchHistory(payload, f, true),
    historyFacets(payload, status, true),
    payload.findGlobal({ slug: 'football-settings', depth: 0, overrideAccess: true }),
  ])
  const rows: HistoryRow[] = res.docs.map((m) => ({
    id: String(m.id), sport: m.sport, country: m.country || '', league: m.league || '', home: m.home, away: m.away,
    status: m.status, period: m.period || null, startsAt: m.startsAt || null, scoreHome: m.scoreHome ?? null, scoreAway: m.scoreAway ?? null,
    odds: [m.preOddsHome ?? m.oddsHome ?? null, m.preOddsDraw ?? m.oddsDraw ?? null, m.preOddsAway ?? m.oddsAway ?? null],
    active: !!m.active, onBoard: !m.syncHidden && m.status !== 'ft', source: m.source === 'api' ? 'api' : 'manual', details: !!m.detailsAt,
  }))
  return (
    <MatchHistoryView
      rows={rows} filter={f} total={res.totalDocs} page={res.page || 1} pages={res.totalPages}
      choices={facetChoices(facets, { sport: f.sport, country: f.country })}
      cursor={{ from: fb.historyFrom || null, done: !!fb.historyDone, enabled: !!fb.enabled && !!(fb.leagues || []).length }}
    />
  )
}
