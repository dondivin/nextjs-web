'use client'
import { useEffect, useRef, useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { toast } from 'sonner'
import { formatDistanceToNowStrict } from 'date-fns'
import { AlertTriangle, Loader2, RefreshCw, Search, Settings2, X } from 'lucide-react'
import { Card, CardAction, CardContent, CardDescription, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { Badge } from '@/backoffice/components/ui/badge'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Label } from '@/backoffice/components/ui/label'
import { Switch } from '@/backoffice/components/ui/switch'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { Sheet, SheetContent, SheetDescription, SheetFooter, SheetHeader, SheetTitle } from '@/backoffice/components/ui/sheet'
import type { FootballForm } from '@/backoffice/lib/forms'
import type { FootballStatus } from '@/football/sync'
import { listBookmakers, saveFootballSettings, searchLeagues, syncFootball, type LeagueOption } from '@/backoffice/actions/football'

const ago = (t: number | null) => (t ? formatDistanceToNowStrict(new Date(t), { addSuffix: true }) : 'never')
const NONE = '__none'

/** Back office → Matches: where the football matches come from (API-Football), and how it's doing. */
export function FootballPanel({ settings, status }: { settings: FootballForm; status: FootballStatus }) {
  const router = useRouter()
  const [open, setOpen] = useState(false)
  const [pending, start] = useTransition()
  const on = status.hasKey && settings.enabled && settings.leagues.length > 0
  const q = status.quota

  function syncNow() {
    start(async () => {
      const r = await syncFootball()
      if (!r.ok) toast.error(r.error)
      else if (r.data?.lastError) toast.error(`API-Football: ${r.data.lastError}`)
      else toast.success('Matches updated from API-Football')
      router.refresh()
    })
  }

  return (
    <Card className="mb-6">
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          API-Football
          {on ? <Badge variant="secondary">On</Badge> : <Badge variant="outline">Off</Badge>}
          {status.live > 0 && <Badge variant="destructive">{status.live} live</Badge>}
        </CardTitle>
        <CardDescription>
          {!status.hasKey
            ? 'Add API_FOOTBALL_KEY to the server’s .env and restart it to get football matches automatically.'
            : on
              ? `Football from ${settings.leagues.length} competition${settings.leagues.length > 1 ? 's' : ''}: today + ${settings.daysAhead} day${settings.daysAhead === 1 ? '' : 's'}, live scores every ${status.economy ? '5 min' : '30 s'}${settings.bookmakerName ? `, odds from ${settings.bookmakerName}` : ', no odds'}. Matches typed by the team stay as they are.`
              : 'Football matches with live scores and odds, filled in automatically. Choose the competitions to follow.'}
        </CardDescription>
        <CardAction className="flex gap-2">
          {on && <Button variant="outline" size="sm" disabled={pending} onClick={syncNow}>{pending ? <Loader2 className="animate-spin" /> : <RefreshCw />}Sync now</Button>}
          <Button size="sm" disabled={!status.hasKey} onClick={() => setOpen(true)}><Settings2 />Settings</Button>
        </CardAction>
      </CardHeader>
      {status.hasKey && (
        <CardContent className="grid gap-3 text-sm">
          <div className="flex flex-wrap gap-x-6 gap-y-1 text-muted-foreground">
            <span>Last update: <b className="font-medium text-foreground">{ago(status.lastOk)}</b></span>
            <span>Matches from the API: <b className="font-medium text-foreground">{status.tracked}</b></span>
            {q.plan && <span>Plan: <b className="font-medium text-foreground">{q.plan}</b>{q.planEnd ? ` (until ${new Date(q.planEnd).toLocaleDateString()})` : ''}</span>}
            {q.dayLeft != null && <span>Calls left today: <b className="font-medium text-foreground">{q.dayLeft.toLocaleString()}{q.dayLimit ? ` / ${q.dayLimit.toLocaleString()}` : ''}</b></span>}
          </div>
          {status.economy && (
            <p className="rounded-md border bg-muted/40 px-3 py-2 text-muted-foreground">
              Economy mode for this plan ({q.dayLimit} calls a day): matches every 6 hours, live scores every 5 minutes, odds for the next 10 matches once a day, no live odds. A paid plan gives live scores every 30 seconds and live odds.
            </p>
          )}
          {status.lastError && (
            <p className="flex items-start gap-2 rounded-md border border-destructive/40 bg-destructive/5 px-3 py-2 text-destructive">
              <AlertTriangle className="mt-0.5 size-4 shrink-0" />
              <span>{status.lastError} <span className="text-muted-foreground">({ago(status.lastErrorAt)})</span></span>
            </p>
          )}
        </CardContent>
      )}
      {open && <FootballSheet economy={status.economy} initial={settings} onClose={() => setOpen(false)} onSaved={() => { setOpen(false); router.refresh() }} />}
    </Card>
  )
}

function FootballSheet({ initial, economy, onClose, onSaved }: { initial: FootballForm; economy: boolean; onClose: () => void; onSaved: () => void }) {
  const [form, setForm] = useState<FootballForm>(initial)
  const [pending, start] = useTransition()
  const [books, setBooks] = useState<{ id: number; name: string }[] | null>(null)
  const set = <K extends keyof FootballForm>(k: K, v: FootballForm[K]) => setForm((f) => ({ ...f, [k]: v }))

  useEffect(() => {
    listBookmakers().then((r) => { if (r.ok) setBooks(r.data || []); else { toast.error(r.error); setBooks([]) } })
  }, [])

  function save() {
    start(async () => {
      const r = await saveFootballSettings(form)
      if (!r.ok) { toast.error(r.error); return }
      if (r.data?.lastError) toast.error(`Saved, but API-Football says: ${r.data.lastError}`)
      else toast.success(form.enabled ? 'Saved — the board is updated' : 'Saved')
      onSaved()
    })
  }

  const chosen = new Set(form.leagues.map((l) => l.leagueId))
  return (
    <Sheet open onOpenChange={(o) => !o && onClose()}>
      <SheetContent className="w-full overflow-y-auto sm:max-w-lg">
        <SheetHeader>
          <SheetTitle>API-Football</SheetTitle>
          <SheetDescription>Which football matches the board gets automatically. Each one also gets its own chat room.</SheetDescription>
        </SheetHeader>
        <div className="grid gap-6 px-4 pb-4">
          <label className="flex items-center justify-between gap-3 text-sm font-medium">
            Show football matches from API-Football
            <Switch checked={form.enabled} onCheckedChange={(v) => set('enabled', v)} />
          </label>

          <div className="grid gap-2">
            <Label>Competitions</Label>
            {form.leagues.length > 0 ? (
              <ul className="grid gap-1.5">
                {form.leagues.map((l) => (
                  <li key={l.leagueId} className="flex items-center gap-3 rounded-md border px-3 py-2">
                    {l.logo ? <img src={l.logo} alt="" className="size-6 object-contain" /> : null}
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-sm font-medium">{l.name}</div>
                      <div className="text-xs text-muted-foreground">{l.country} · season {l.season}</div>
                    </div>
                    <Button variant="ghost" size="icon-sm" aria-label={`Remove ${l.name}`} onClick={() => set('leagues', form.leagues.filter((x) => x.leagueId !== l.leagueId))}><X /></Button>
                  </li>
                ))}
              </ul>
            ) : <p className="text-sm text-muted-foreground">None yet: search below and add the ones to follow.</p>}
            <LeagueSearch chosen={chosen} onAdd={(l) => set('leagues', [...form.leagues, { leagueId: l.leagueId, name: l.name, country: l.country, logo: l.logo, season: l.season }])} />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="grid gap-2">
              <Label htmlFor="fb-days">Days ahead</Label>
              <Input id="fb-days" type="number" min={0} max={7} value={form.daysAhead} onChange={(e) => set('daysAhead', Math.max(0, Math.min(7, Number(e.target.value) || 0)))} />
              <p className="text-xs text-muted-foreground">0 = today only</p>
            </div>
            <div className="grid content-end gap-2">
              <p className="text-xs text-muted-foreground">Finished matches leave the board and the chat at the final whistle; they stay in Matches → History and the site&apos;s Results.</p>
            </div>
          </div>

          <div className="grid gap-2">
            <Label>Odds (1 · X · 2) from</Label>
            <Select value={form.bookmakerId ? String(form.bookmakerId) : NONE} onValueChange={(v) => { const b = books?.find((x) => String(x.id) === v); set('bookmakerId', b ? b.id : null); set('bookmakerName', b ? b.name : null) }}>
              <SelectTrigger className="w-full">{books === null ? <span className="text-muted-foreground">Loading bookmakers…</span> : <SelectValue />}</SelectTrigger>
              <SelectContent>
                <SelectItem value={NONE}>No odds</SelectItem>
                {(books || []).map((b) => <SelectItem key={b.id} value={String(b.id)}>{b.name}</SelectItem>)}
              </SelectContent>
            </Select>
            <p className="text-xs text-muted-foreground">Before kick-off: this bookmaker’s “Match Winner” prices, updated every 3 hours. During the match: API-Football’s live odds, every minute (when your plan includes them).</p>
          </div>

          <label className="flex items-start justify-between gap-3 text-sm font-medium">
            <span className="grid gap-1">
              Goals and cards in the match chat
              <span className="text-xs font-normal text-muted-foreground">Each goal and card appears in the match’s chat room as it happens (with the live scores{economy ? ': on your plan, only when the score changes' : ''}). A goal taken back by VAR is marked as such.</span>
            </span>
            <Switch checked={form.matchEvents} onCheckedChange={(v) => set('matchEvents', v)} />
          </label>
        </div>
        <SheetFooter className="mt-auto border-t">
          <Button disabled={pending} onClick={save}>{pending && <Loader2 className="animate-spin" />}Save</Button>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
        </SheetFooter>
      </SheetContent>
    </Sheet>
  )
}

function LeagueSearch({ chosen, onAdd }: { chosen: Set<number>; onAdd: (l: LeagueOption) => void }) {
  const [q, setQ] = useState('')
  const [res, setRes] = useState<LeagueOption[] | null>(null)
  const [busy, setBusy] = useState(false)
  const seq = useRef(0)
  useEffect(() => {
    const t = q.trim()
    if (t.length < 2) { setRes(null); return }
    const n = ++seq.current
    const id = setTimeout(() => {
      setBusy(true)
      searchLeagues(t).then((r) => {
        if (n !== seq.current) return
        setBusy(false)
        if (r.ok) setRes(r.data || []); else { toast.error(r.error); setRes([]) }
      })
    }, 300)
    return () => clearTimeout(id)
  }, [q])
  return (
    <div className="grid gap-2">
      <div className="relative">
        <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
        <Input className="pl-8" placeholder="Search a competition or a country (e.g. Premier League, France)" value={q} onChange={(e) => setQ(e.target.value)} aria-label="Search competitions" />
        {busy && <Loader2 className="absolute top-1/2 right-2.5 size-4 -translate-y-1/2 animate-spin text-muted-foreground" />}
      </div>
      {res && (
        <ul className="grid max-h-72 gap-1 overflow-y-auto rounded-md border p-1">
          {res.length === 0 && <li className="px-2 py-1.5 text-sm text-muted-foreground">Nothing found.</li>}
          {res.map((l) => (
            <li key={l.leagueId}>
              <button type="button" disabled={chosen.has(l.leagueId)} onClick={() => onAdd(l)} className="flex w-full items-center gap-3 rounded px-2 py-1.5 text-left text-sm hover:bg-accent disabled:opacity-50">
                {l.logo ? <img src={l.logo} alt="" className="size-5 object-contain" /> : null}
                <span className="min-w-0 flex-1 truncate">{l.name} <span className="text-muted-foreground">· {l.country}{l.type === 'Cup' ? ' · cup' : ''}</span></span>
                <span className="text-xs text-muted-foreground">{chosen.has(l.leagueId) ? 'Added' : 'Add'}</span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
