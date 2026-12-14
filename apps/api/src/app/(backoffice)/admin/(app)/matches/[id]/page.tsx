import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { MatchDetailView } from '@/backoffice/views/match-detail'
import { matchDetails } from '@/football/ondemand'
import type { MatchDetails } from '@/football/details'

export const metadata: Metadata = { title: 'Match' }
export const dynamic = 'force-dynamic'

/** One match with everything stored about it. API-Football matches without statistics yet are fetched on opening (1 call). */
export default async function MatchDetailPage({ params }: { params: Promise<{ id: string }> }) {
  await requireUser('editor', 'moderator')
  const { id } = await params
  if (!/^[a-f0-9]{24}$/i.test(id)) notFound()
  const payload = await payloadClient()
  const read = () => payload.findByID({ collection: 'matches', id, depth: 0, overrideAccess: true, disableErrors: true })
  let m = await read()
  if (!m) notFound()
  if (await matchDetails(payload, m)) m = (await read()) || m
  return (
    <MatchDetailView
      m={{
        id: String(m.id), sport: m.sport, country: m.country || '', league: m.league || '', leagueLogo: m.leagueLogo || null,
        home: m.home, away: m.away, homeLogo: m.homeLogo || null, awayLogo: m.awayLogo || null,
        status: m.status, period: m.period || null, minute: m.minute ?? null, startsAt: m.startsAt || null,
        scoreHome: m.scoreHome ?? null, scoreAway: m.scoreAway ?? null,
        odds: [m.oddsHome ?? null, m.oddsDraw ?? null, m.oddsAway ?? null],
        preOdds: [m.preOddsHome ?? null, m.preOddsDraw ?? null, m.preOddsAway ?? null],
        active: !!m.active, onBoard: !m.syncHidden && m.status !== 'ft', source: m.source === 'api' ? 'api' : 'manual', apiId: m.apiId ?? null, detailsAt: m.detailsAt || null,
      }}
      details={(m.details as MatchDetails | null) || null}
    />
  )
}
