'use client'
import Link from 'next/link'
import { useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { useSiteUrl } from '@/backoffice/lib/site-url'
import { toast } from 'sonner'
import { format, formatDistanceToNowStrict } from 'date-fns'
import { ArrowLeft, BarChart3, ExternalLink, RefreshCw } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import { EmptyState } from '@/backoffice/components/empty-state'
import { Badge } from '@/backoffice/components/ui/badge'
import { Button } from '@/backoffice/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { refreshMatchDetails } from '@/backoffice/actions/football'
import type { DetailPlayer, MatchDetails } from '@/football/details'

type M = {
  id: string; sport: string; country: string; league: string; leagueLogo: string | null
  home: string; away: string; homeLogo: string | null; awayLogo: string | null
  status: string; period: string | null; minute: number | null; startsAt: string | null
  scoreHome: number | null; scoreAway: number | null; odds: (number | null)[]; preOdds: (number | null)[]
  active: boolean; onBoard: boolean; source: 'api' | 'manual'; apiId: number | null; detailsAt: string | null
}

const STAT: Record<string, string> = {
  possession: 'Possession', xg: 'Expected goals (xG)', shots: 'Total shots', shotsOn: 'Shots on target', shotsOff: 'Shots off target',
  blocked: 'Blocked shots', inside: 'Shots inside the box', outside: 'Shots outside the box', corners: 'Corners', offsides: 'Offsides',
  fouls: 'Fouls', yellow: 'Yellow cards', red: 'Red cards', saves: 'Goalkeeper saves', passes: 'Passes', passesOk: 'Accurate passes',
  passesPct: 'Pass accuracy', freeKicks: 'Free kicks',
}
const EV: Record<string, string> = { goal: '⚽ Goal', own: '⚽ Own goal', pen: '⚽ Penalty', miss: '✕ Missed penalty', yellow: '🟨 Yellow card', red: '🟥 Red card', red2: '🟥 Second yellow', sub: '⇄ Substitution', var: 'VAR' }

/* eslint-disable @next/next/no-img-element */
const Logo = ({ src, size = 40 }: { src: string | null; size?: number }) =>
  src ? <img src={src} alt="" width={size} height={size} className="shrink-0 rounded bg-white object-contain p-0.5" /> : null

function Players({ list, bench }: { list: DetailPlayer[]; bench?: boolean }) {
  return (
    <ol className="divide-y text-sm">
      {list.map((p, i) => (
        <li key={i} className={'grid grid-cols-[2rem_1fr_auto_2.75rem] items-center gap-2 py-1.5' + (bench && !p.min ? ' opacity-50' : '')}>
          <span className="text-right font-mono text-xs text-muted-foreground">{p.num ?? ''}</span>
          <span className="truncate">{p.n}{p.c && <Badge variant="outline" className="ml-1.5 px-1 py-0 text-[10px]">C</Badge>}{p.pos && <span className="ml-1.5 text-xs text-muted-foreground">{p.pos}</span>}</span>
          <span className="text-xs">{'⚽'.repeat(p.g || 0)}{p.y ? '🟨' : ''}{p.rc ? '🟥' : ''}{p.as ? ` +${p.as}A` : ''}</span>
          <span className={'rounded text-center font-mono text-xs text-white ' + (!p.r ? '' : p.r >= 7.5 ? 'bg-emerald-600' : p.r >= 6.5 ? 'bg-amber-600' : 'bg-red-700')}>{p.r ? p.r.toFixed(1) : ''}</span>
        </li>
      ))}
    </ol>
  )
}

export function MatchDetailView({ m, details: d }: { m: M; details: MatchDetails | null }) {
  const site = useSiteUrl()
  const router = useRouter()
  const [pending, start] = useTransition()
  const refresh = () => start(async () => { const r = await refreshMatchDetails(m.id); if (r.ok) { toast.success('Updated from API-Football.'); router.refresh() } else toast.error(r.error) })
  const played = m.status !== 'upcoming'
  const odds = m.preOdds.some(Boolean) ? m.preOdds : m.odds
  const won = m.status === 'ft' && m.scoreHome != null && m.scoreAway != null ? (m.scoreHome > m.scoreAway ? 0 : m.scoreHome < m.scoreAway ? 2 : 1) : -1
  const evs = (d?.events || []).filter((e) => e.detail !== 'shootout')

  return (
    <>
      <PageHeader title={`${m.home} – ${m.away}`} description={[m.league, m.country, m.startsAt ? format(new Date(m.startsAt), 'EEEE d MMMM yyyy · HH:mm') : ''].filter(Boolean).join(' · ')}>
        <Button variant="outline" asChild><Link href="/admin/matches/history"><ArrowLeft />History</Link></Button>
        {m.active && m.onBoard && <Button variant="outline" asChild><a href={`${site}/en/chat/${m.id}`} target="_blank" rel="noreferrer"><ExternalLink />Match chat</a></Button>}
        {m.source === 'api' && m.apiId && <Button onClick={refresh} disabled={pending}><RefreshCw className={pending ? 'animate-spin' : ''} />Refresh from API-Football</Button>}
      </PageHeader>

      <div className="grid gap-4">
        <Card>
          <CardContent className="flex flex-col gap-4">
            <div className="grid grid-cols-[1fr_auto_1fr] items-center gap-4">
              <div className="flex flex-col items-center gap-2 text-center"><Logo src={m.homeLogo} size={56} /><b>{m.home}</b></div>
              <div className="flex flex-col items-center gap-1">
                <span className="font-mono text-4xl font-semibold">{played ? `${m.scoreHome ?? 0} – ${m.scoreAway ?? 0}` : 'vs'}</span>
                <Badge variant={m.status === 'live' ? 'destructive' : 'outline'}>{m.status === 'live' ? `Live${m.minute != null ? ` ${m.minute}'` : ''}` : m.status === 'ft' ? 'Finished' : 'Upcoming'}{m.period ? ` · ${m.period}` : ''}</Badge>
                {d && <span className="font-mono text-xs text-muted-foreground">{[d.ht && `HT ${d.ht.join('–')}`, d.et && `ET ${d.et.join('–')}`, d.pen && `Pens ${d.pen.join('–')}`].filter(Boolean).join(' · ')}</span>}
              </div>
              <div className="flex flex-col items-center gap-2 text-center"><Logo src={m.awayLogo} size={56} /><b>{m.away}</b></div>
            </div>
            <div className="flex flex-wrap justify-center gap-x-4 gap-y-1 text-sm text-muted-foreground">
              {d?.round && <span>{d.round}</span>}
              {d?.venue && <span>{d.venue}{d.city ? `, ${d.city}` : ''}</span>}
              {d?.referee && <span>Referee: {d.referee}</span>}
              <span>{m.source === 'api' ? `API-Football #${m.apiId}` : 'Added by hand'}</span>
              <span>{!m.active ? 'Switched off' : m.onBoard ? 'On the board' : 'Results page only'}</span>
              {m.detailsAt && <span>Statistics fetched {formatDistanceToNowStrict(new Date(m.detailsAt), { addSuffix: true })}</span>}
            </div>
            {odds.some(Boolean) && (
              <div className="mx-auto grid w-full max-w-md grid-cols-3 gap-2">
                {['1', 'X', '2'].map((k, i) => (
                  <div key={k} className={'flex items-center justify-between rounded-md border px-3 py-2 ' + (won === i ? 'border-emerald-600 bg-emerald-600/10' : '')}>
                    <span className="text-xs font-semibold text-muted-foreground">{k}</span><span className="font-mono">{odds[i] ? odds[i]!.toFixed(2) : '–'}</span>
                  </div>
                ))}
                <p className="col-span-3 text-center text-xs text-muted-foreground">{m.preOdds.some(Boolean) ? 'Odds before kick-off' : 'Current odds'}</p>
              </div>
            )}
          </CardContent>
        </Card>

        {!d ? (
          <Card><CardContent><EmptyState icon={BarChart3} title="No statistics">{m.source === 'api' ? 'API-Football has none for this match yet (or the daily quota is low). Use Refresh to ask again.' : 'Matches added by hand have no statistics.'}</EmptyState></CardContent></Card>
        ) : (
          <div className="grid gap-4 lg:grid-cols-2">
            {!!d.stats?.length && (
              <Card>
                <CardHeader><CardTitle>Statistics</CardTitle></CardHeader>
                <CardContent className="flex flex-col gap-3">
                  {d.stats.map((s) => {
                    const h = parseFloat(String(s.h)) || 0, a = parseFloat(String(s.a)) || 0, t = h + a
                    return (
                      <div key={s.k}>
                        <div className="mb-1 grid grid-cols-[4rem_1fr_4rem] text-sm">
                          <b className={'font-mono ' + (h > a ? '' : 'text-muted-foreground')}>{s.h ?? '–'}</b>
                          <span className="text-center text-muted-foreground">{STAT[s.k] || s.k}</span>
                          <b className={'text-right font-mono ' + (a > h ? '' : 'text-muted-foreground')}>{s.a ?? '–'}</b>
                        </div>
                        <div className="flex h-1.5 gap-1">
                          <i className="rounded-full bg-sky-500" style={{ width: `${t ? (h / t) * 100 : 50}%` }} />
                          <i className="rounded-full bg-emerald-500" style={{ width: `${t ? (a / t) * 100 : 50}%` }} />
                        </div>
                      </div>
                    )
                  })}
                </CardContent>
              </Card>
            )}
            {!!evs.length && (
              <Card>
                <CardHeader><CardTitle>Timeline</CardTitle></CardHeader>
                <CardContent>
                  <ol className="flex flex-col gap-1 text-sm">
                    {evs.map((e, i) => (
                      <li key={i} className={'grid grid-cols-[3.5rem_9rem_1fr] items-baseline gap-2 rounded px-2 py-1 ' + (e.side === 'away' ? 'bg-muted/50' : '')}>
                        <span className="font-mono text-muted-foreground">{e.min}{e.x ? `+${e.x}` : ''}&apos;</span>
                        <span>{EV[e.t] || e.t}</span>
                        <span className="truncate">
                          <b className="font-medium">{e.t === 'sub' ? `${e.other || '?'} ↔ ${e.player || '?'}` : e.player || ''}</b>
                          <span className="text-muted-foreground"> · {e.side === 'home' ? m.home : m.away}{e.t === 'goal' && e.other ? ` · assist ${e.other}` : ''}{e.t === 'var' && e.detail ? ` · ${e.detail}` : ''}</span>
                        </span>
                      </li>
                    ))}
                  </ol>
                </CardContent>
              </Card>
            )}
            {(d.lineups || []).map((l) => (
              <Card key={l.side}>
                <CardHeader>
                  <CardTitle className="flex items-center gap-2"><Logo src={l.side === 'home' ? m.homeLogo : m.awayLogo} size={24} />{l.side === 'home' ? m.home : m.away}</CardTitle>
                  <p className="text-sm text-muted-foreground">{[l.formation, l.coach && `Coach: ${l.coach}`].filter(Boolean).join(' · ')}</p>
                </CardHeader>
                <CardContent>
                  <Players list={l.xi} />
                  {!!l.subs.length && <><h4 className="mb-1 mt-4 text-xs font-semibold uppercase tracking-wide text-muted-foreground">Substitutes</h4><Players list={[...l.subs.filter((p) => p.min), ...l.subs.filter((p) => !p.min)]} bench /></>}
                </CardContent>
              </Card>
            ))}
          </div>
        )}
      </div>
    </>
  )
}
