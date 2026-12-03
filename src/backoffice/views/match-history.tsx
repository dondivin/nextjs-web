'use client'
import Link from 'next/link'
import { useEffect, useState, useTransition } from 'react'
import { usePathname, useRouter } from 'next/navigation'
import { toast } from 'sonner'
import { format } from 'date-fns'
import { ArrowLeft, BarChart3, ChevronLeft, ChevronRight, History, Search, CloudDownload } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import { EmptyState } from '@/backoffice/components/empty-state'
import { Badge } from '@/backoffice/components/ui/badge'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/backoffice/components/ui/table'
import { fetchOlderResults } from '@/backoffice/actions/football'

export type HistoryRow = {
  id: string; sport: string; country: string; league: string; home: string; away: string
  status: string; period: string | null; startsAt: string | null; scoreHome: number | null; scoreAway: number | null
  odds: (number | null)[]; active: boolean; onBoard: boolean; source: 'api' | 'manual'; details: boolean
}
type Filter = { status: string; q: string; sport: string; country: string; league: string; from: string; to: string; page: number }

const STATUS = [['all', 'All'], ['ft', 'Finished'], ['live', 'Live'], ['upcoming', 'Upcoming'], ['off', 'Postponed / cancelled']] as const
const ANY = '__any'

function StatusBadge({ r }: { r: HistoryRow }) {
  if (r.period && ['PST', 'CANC', 'ABD', 'AWD', 'WO', 'SUSP', 'INT'].includes(r.period)) return <Badge variant="secondary">{r.period}</Badge>
  if (r.status === 'live') return <Badge variant="destructive">Live{r.period ? ` · ${r.period}` : ''}</Badge>
  if (r.status === 'ft') return <Badge variant="outline">Finished{r.period && r.period !== 'FT' ? ` · ${r.period}` : ''}</Badge>
  return <Badge variant="outline" className="text-muted-foreground">Upcoming</Badge>
}

export function MatchHistoryView({ rows, filter, total, page, pages, choices, cursor }: {
  rows: HistoryRow[]; filter: Filter; total: number; page: number; pages: number
  choices: { sports: string[]; countries: string[]; leagues: string[] }
  cursor: { from: string | null; done: boolean; enabled: boolean }
}) {
  const router = useRouter(), path = usePathname()
  const [pending, start] = useTransition()
  const [q, setQ] = useState(filter.q)
  useEffect(() => setQ(filter.q), [filter.q])

  const go = (patch: Partial<Filter>) => {
    const f = { ...filter, page: 1, ...patch }
    const u = new URLSearchParams()
    for (const [k, v] of Object.entries(f)) if (v && v !== 'all' && !(k === 'page' && v === 1)) u.set(k, String(v))
    start(() => router.push(u.size ? `${path}?${u}` : path))
  }
  // typing: wait for a pause
  useEffect(() => { if (q === filter.q) return; const t = setTimeout(() => go({ q }), 350); return () => clearTimeout(t) })   // eslint-disable-line react-hooks/exhaustive-deps

  const older = () => start(async () => {
    const r = await fetchOlderResults()
    if (!r.ok) { toast.error(r.error); return }
    const d = r.data!
    toast.success(d.added ? `${d.added} matches saved${d.from ? ` (back to ${format(new Date(d.from), 'd MMM yyyy')})` : ''}.` : d.end ? 'Nothing older: the whole history your plan allows is saved.' : 'Nothing fetched now (quota or calls per minute). Try again in a minute.')
    router.refresh()
  })

  const pick = (key: 'sport' | 'country' | 'league', list: string[], label: string) => (
    <Select value={filter[key] || ANY} onValueChange={(v) => go(key === 'sport' ? { sport: v === ANY ? '' : v, country: '', league: '' } : key === 'country' ? { country: v === ANY ? '' : v, league: '' } : { league: v === ANY ? '' : v })}>
      <SelectTrigger size="sm" className="w-44"><SelectValue /></SelectTrigger>
      <SelectContent>
        <SelectItem value={ANY}>{label}</SelectItem>
        {list.map((x) => <SelectItem key={x} value={x}>{x}</SelectItem>)}
      </SelectContent>
    </Select>
  )
  const odd = (n: number | null) => (n ? n.toFixed(2) : '–')

  return (
    <>
      <PageHeader title="Match history" description="Every match saved, also the ones taken off the board. Matches opened here without statistics are fetched from API-Football once, then kept.">
        <Button variant="outline" asChild><Link href="/admin/matches"><ArrowLeft />Matches</Link></Button>
        {cursor.enabled && (
          <Button onClick={older} disabled={pending || cursor.done} title={cursor.done ? 'The whole history your plan allows is saved' : undefined}>
            <CloudDownload />{cursor.done ? 'All history saved' : 'Fetch 3 older days'}
          </Button>
        )}
      </PageHeader>

      <div className="mb-3 flex flex-wrap items-center gap-2">
        <div className="relative w-full sm:w-64">
          <Search className="pointer-events-none absolute left-2.5 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Team, competition, country" className="pl-8" aria-label="Search" />
        </div>
        <Select value={filter.status} onValueChange={(v) => go({ status: v })}>
          <SelectTrigger size="sm" className="w-48"><SelectValue /></SelectTrigger>
          <SelectContent>{STATUS.map(([v, l]) => <SelectItem key={v} value={v}>{l}</SelectItem>)}</SelectContent>
        </Select>
        {pick('sport', choices.sports, 'Every sport')}
        {pick('country', choices.countries, 'Every country')}
        {pick('league', choices.leagues, 'Every competition')}
        <label className="flex items-center gap-1.5 text-sm text-muted-foreground">From <Input type="date" className="h-8 w-36" value={filter.from} onChange={(e) => go({ from: e.target.value })} /></label>
        <label className="flex items-center gap-1.5 text-sm text-muted-foreground">To <Input type="date" className="h-8 w-36" value={filter.to} onChange={(e) => go({ to: e.target.value })} /></label>
      </div>
      <p className="mb-2 text-sm text-muted-foreground" aria-live="polite">
        {pending ? 'Loading…' : `${total} ${total === 1 ? 'match' : 'matches'}`}
        {cursor.from && <> · results saved back to {format(new Date(cursor.from), 'd MMM yyyy')}</>}
      </p>

      <div className={'rounded-md border' + (pending ? ' opacity-60' : '')}>
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Date</TableHead><TableHead>Match</TableHead><TableHead className="text-center">Score</TableHead>
              <TableHead>Status</TableHead><TableHead className="hidden lg:table-cell">Odds 1 · X · 2</TableHead><TableHead>Site</TableHead><TableHead />
            </TableRow>
          </TableHeader>
          <TableBody>
            {rows.length ? rows.map((r) => (
              <TableRow key={r.id}>
                <TableCell className="whitespace-nowrap text-sm">{r.startsAt ? format(new Date(r.startsAt), 'd MMM yyyy · HH:mm') : '–'}</TableCell>
                <TableCell>
                  <Link href={`/admin/matches/${r.id}`} className="font-medium hover:underline">{r.home} – {r.away}</Link>
                  <div className="text-xs text-muted-foreground">{[r.league, r.country].filter(Boolean).join(' · ') || r.sport}</div>
                </TableCell>
                <TableCell className="text-center font-mono">{r.status === 'upcoming' ? '–' : `${r.scoreHome ?? 0} – ${r.scoreAway ?? 0}`}</TableCell>
                <TableCell><StatusBadge r={r} /></TableCell>
                <TableCell className="hidden font-mono text-xs lg:table-cell">{r.odds.some(Boolean) ? r.odds.map(odd).join(' · ') : '–'}</TableCell>
                <TableCell>{!r.active ? <Badge variant="secondary">Off</Badge> : r.onBoard ? <Badge variant="outline" className="text-success">On the board</Badge> : <span className="text-xs text-muted-foreground">Results only</span>}</TableCell>
                <TableCell className="text-right">
                  <Button variant="ghost" size="sm" asChild><Link href={`/admin/matches/${r.id}`}>{r.details ? <BarChart3 /> : null}Open</Link></Button>
                </TableCell>
              </TableRow>
            )) : (
              <TableRow><TableCell colSpan={7}><EmptyState icon={History} title="No matches">Change the filters{cursor.enabled && !cursor.done ? ', or fetch older days from API-Football' : ''}.</EmptyState></TableCell></TableRow>
            )}
          </TableBody>
        </Table>
      </div>

      {pages > 1 && (
        <div className="mt-3 flex items-center justify-end gap-2 text-sm text-muted-foreground">
          Page {page} of {pages}
          <Button variant="outline" size="icon" disabled={page <= 1 || pending} onClick={() => go({ page: page - 1 })} aria-label="Previous page"><ChevronLeft /></Button>
          <Button variant="outline" size="icon" disabled={page >= pages || pending} onClick={() => go({ page: page + 1 })} aria-label="Next page"><ChevronRight /></Button>
        </div>
      )}
    </>
  )
}
