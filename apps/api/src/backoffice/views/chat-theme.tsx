'use client'
import { useCallback, useEffect, useMemo, useRef, useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { useSiteOrigin, useSiteUrl } from '@/backoffice/lib/site-url'
import { toast } from 'sonner'
import { Check, ExternalLink, Loader2, Monitor, RotateCcw, Smartphone, Undo2 } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Switch } from '@/backoffice/components/ui/switch'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from '@/backoffice/components/ui/alert-dialog'
import { isThemeColor, THEME, THEME_FIELDS, themeCss, type ThemeField, type ThemeValues } from '@/chat/theme'
import { saveChatTheme } from '@/backoffice/actions/content'

const DEFAULTS: ThemeValues = Object.fromEntries(THEME_FIELDS.map((f) => [f.key, f.def]))
const same = (a: ThemeValues, b: ThemeValues) => THEME_FIELDS.every((f) => a[f.key] === b[f.key])

/** #rrggbb for the colour picker (rgba / short forms: their colour without the transparency). */
function hexOf(v: string) {
  const s = v.trim()
  if (/^#[0-9a-f]{6}/i.test(s)) return s.slice(0, 7)
  if (/^#[0-9a-f]{3,4}$/i.test(s)) return '#' + [1, 2, 3].map((i) => s[i] + s[i]).join('')
  const m = s.match(/^rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)/i)
  if (m) return '#' + [m[1], m[2], m[3]].map((n) => Math.min(255, Math.round(+n)).toString(16).padStart(2, '0')).join('')
  return '#000000'
}

/**
 * The default chat theme (OddsClub), field by field (src/chat/theme.ts), with the real chat beside it: a frame of the site's
 * chat (?theme-preview) that gets the values live. Saving changes it for everyone who uses this theme (other themes stay).
 */
export function ChatThemeView({ initial, locale }: { initial: ThemeValues; locale: string }) {
  // the preview frame is the real site, maybe on another address than this back office: messages go to its origin only
  const site = useSiteUrl(), siteOrigin = useSiteOrigin()
  const router = useRouter()
  const [saved, setSaved] = useState(initial)
  const [v, setV] = useState(initial)
  const [device, setDevice] = useState<'phone' | 'desktop'>('desktop')
  const [confirmReset, setConfirmReset] = useState(false)
  const [pending, start] = useTransition()
  const frame = useRef<HTMLIFrameElement>(null)
  const box = useRef<HTMLDivElement>(null)
  const [room, setRoom] = useState(600)   // the preview column's inner width
  useEffect(() => {
    const el = box.current; if (!el) return
    const ro = new ResizeObserver(() => setRoom(el.clientWidth - 24))
    ro.observe(el)
    return () => ro.disconnect()
  }, [])
  const vp = device === 'phone' ? { w: 390, h: 780 } : { w: 1280, h: 800 }
  const scale = Math.min(1, room / vp.w)
  const dirty = !same(v, saved)
  const changed = useMemo(() => THEME_FIELDS.filter((f) => v[f.key] !== f.def).length, [v])
  const css = useMemo(() => themeCss(v, true), [v])

  const send = useCallback(() => frame.current?.contentWindow?.postMessage({ type: 'oc-theme', css }, siteOrigin), [css, siteOrigin])
  useEffect(() => { send() }, [send])
  useEffect(() => {
    const on = (e: MessageEvent) => { if (e.origin === siteOrigin && e.data?.type === 'oc-theme-ready') send() }
    window.addEventListener('message', on)
    return () => window.removeEventListener('message', on)
  }, [send, siteOrigin])
  // leaving with unsaved changes
  useEffect(() => {
    if (!dirty) return
    const warn = (e: BeforeUnloadEvent) => { e.preventDefault() }
    window.addEventListener('beforeunload', warn)
    return () => window.removeEventListener('beforeunload', warn)
  }, [dirty])

  const set = (key: string, value: string | number | boolean) => setV((o) => ({ ...o, [key]: value }))
  const save = () => start(async () => {
    const r = await saveChatTheme(v)
    if (!r.ok) { toast.error(r.error); return }
    setSaved(v); toast.success('Chat theme saved. Open chats show it after a reload.'); router.refresh()
  })

  return (
    <div>
      <PageHeader
        title="Chat theme"
        description="The default OddsClub look of the chat: colours, bubbles, text sizes, wallpaper and layout. Members who picked another theme (WhatsApp, Telegram…) or their own font / wallpaper keep their choice."
      >
        <Button type="button" variant="ghost" disabled={pending || !changed} onClick={() => setConfirmReset(true)}><RotateCcw />Back to defaults</Button>
        <Button type="button" variant="outline" disabled={pending || !dirty} onClick={() => setV(saved)}><Undo2 />Undo changes</Button>
        <Button type="button" disabled={pending || !dirty} onClick={save}>{pending ? <Loader2 className="animate-spin" /> : <Check />}Save theme</Button>
      </PageHeader>
      <p className="-mt-3 mb-5 text-sm text-muted-foreground">
        {dirty ? 'Unsaved changes — the preview shows them, the site doesn’t yet.' : changed ? `${changed} value${changed === 1 ? '' : 's'} changed from the original theme.` : 'The original theme, unchanged.'}
      </p>

      <div className="grid items-start gap-6 xl:grid-cols-[minmax(0,1fr)_minmax(0,1.15fr)]">
        <div className="flex min-w-0 flex-col gap-6">
          {THEME.map((sec) => (
            <Card key={sec.id}>
              <CardHeader><CardTitle>{sec.title}</CardTitle><CardDescription>{sec.description}</CardDescription></CardHeader>
              <CardContent className="grid gap-x-6 gap-y-4 sm:grid-cols-2">
                {sec.fields.map((f) => <Field key={f.key} f={f} value={v[f.key]} onChange={(x) => set(f.key, x)} />)}
              </CardContent>
            </Card>
          ))}
        </div>

        <div className="xl:sticky xl:top-20">
          <Card className="gap-3 overflow-hidden py-3">
            <div className="flex items-center justify-between gap-2 px-4">
              <div className="flex rounded-lg border p-0.5" role="radiogroup" aria-label="Preview size">
                {([['desktop', 'Computer', Monitor], ['phone', 'Phone', Smartphone]] as const).map(([k, label, Icon]) => (
                  <button key={k} type="button" role="radio" aria-checked={device === k} onClick={() => setDevice(k)}
                    className={'flex items-center gap-1.5 rounded-md px-2.5 py-1 text-sm transition-colors ' + (device === k ? 'bg-primary text-primary-foreground' : 'text-muted-foreground hover:bg-muted')}>
                    <Icon className="size-4" />{label}
                  </button>
                ))}
              </div>
              <Button asChild variant="ghost" size="sm"><a href={`${site}/${locale}/chat`} target="_blank" rel="noopener"><ExternalLink />Open the chat</a></Button>
            </div>
            <div ref={box} className="grid place-items-center bg-muted/40 px-3 py-3">
              {/* a real screen size (the chat's layout depends on it), scaled down to fit */}
              <div className="overflow-hidden rounded-xl border bg-background shadow-sm" style={{ width: vp.w * scale, height: vp.h * scale }}>
                <iframe ref={frame} title="Chat preview" src={`${site}/${locale}/chat/lounge?theme-preview=1`} onLoad={send}
                  className="block origin-top-left border-0" style={{ width: vp.w, height: vp.h, transform: `scale(${scale})` }} />
              </div>
            </div>
            <p className="px-4 text-xs text-muted-foreground">The real chat (the community lounge), as you see it with this account. Open other rooms inside it to check them too — your own bubbles show where you have written.</p>
          </Card>
        </div>
      </div>

      <AlertDialog open={confirmReset} onOpenChange={setConfirmReset}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Back to the original theme?</AlertDialogTitle>
            <AlertDialogDescription>Every value goes back to the original OddsClub theme. Nothing changes on the site until you save.</AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction onClick={() => setV(DEFAULTS)}>Reset</AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  )
}

/** One value: colour, size, choice or switch, with a reset to the original when changed. */
function Field({ f, value, onChange }: { f: ThemeField; value: string | number | boolean; onChange: (v: string | number | boolean) => void }) {
  const id = 'th' + f.key.replace(/[^a-z0-9]/gi, '')
  const isDef = value === f.def
  const reset = !isDef && (
    <button type="button" className="ml-auto text-xs text-muted-foreground underline-offset-2 hover:text-foreground hover:underline" onClick={() => onChange(f.def)}>Reset</button>
  )
  const label = (
    <div className="flex items-baseline gap-2">
      <label htmlFor={id} className="text-sm font-medium">{f.label}</label>
      {!isDef && <span className="size-1.5 shrink-0 translate-y-[-2px] rounded-full bg-primary" aria-label="changed" />}
      {reset}
    </div>
  )
  const hint = f.hint && <p className="text-xs text-muted-foreground">{f.hint}</p>

  if (f.type === 'color') return <ColorField id={id} label={label} hint={hint} value={String(value)} onChange={onChange} />
  if (f.type === 'px' || f.type === 'pct' || f.type === 'num') {
    const n = Number(value), unit = f.type === 'px' ? 'px' : f.type === 'pct' ? '%' : ''
    return (
      <div className="grid gap-1.5">
        {label}
        <div className="flex items-center gap-3">
          <input id={id} type="range" min={f.min} max={f.max} step={f.type === 'num' ? f.step : f.type === 'px' ? f.step || 1 : 1} value={n}
            onChange={(e) => onChange(Number(e.target.value))} className="h-2 flex-1 cursor-pointer accent-primary" />
          <span className="w-16 shrink-0 text-right text-sm tabular-nums">{n}{unit}</span>
        </div>
        {hint}
      </div>
    )
  }
  if (f.type === 'select') return (
    <div className="grid gap-1.5">
      {label}
      <Select value={String(value)} onValueChange={onChange}>
        <SelectTrigger id={id} className="w-full"><SelectValue /></SelectTrigger>
        <SelectContent>{f.options.map((o) => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}</SelectContent>
      </Select>
      {hint}
    </div>
  )
  return (
    <div className="grid content-start gap-1.5">
      {label}
      <div className="flex items-center gap-2 text-sm"><Switch id={id} checked={!!value} onCheckedChange={onChange} />{value ? 'Shown' : 'Hidden'}</div>
      {hint}
    </div>
  )
}

/** A colour: the picker for the colour, the text field for an exact value (with transparency: rgba(…), #rrggbbaa). */
function ColorField({ id, label, hint, value, onChange }: { id: string; label: React.ReactNode; hint: React.ReactNode; value: string; onChange: (v: string) => void }) {
  const [text, setText] = useState(value)
  useEffect(() => { setText(value) }, [value])
  const ok = isThemeColor(text)
  return (
    <div className="grid gap-1.5">
      {label}
      <div className="flex items-center gap-2">
        <span className="relative size-9 shrink-0 overflow-hidden rounded-md border bg-[repeating-conic-gradient(#ccc_0_25%,#fff_0_50%)] bg-[length:10px_10px]">
          <span className="absolute inset-0" style={{ background: ok ? text : value }} />
          <input type="color" aria-label="Pick a colour" value={hexOf(value)} onChange={(e) => onChange(e.target.value.toUpperCase())} className="absolute inset-0 size-full cursor-pointer opacity-0" />
        </span>
        <Input id={id} value={text} spellCheck={false} aria-invalid={!ok} className="font-mono text-xs"
          onChange={(e) => { setText(e.target.value); if (isThemeColor(e.target.value)) onChange(e.target.value.trim()) }}
          onBlur={() => { if (!ok) setText(value) }} />
      </div>
      {!ok ? <p className="text-xs text-destructive">A colour like #1F6FE0 or rgba(0,0,0,.2)</p> : hint}
    </div>
  )
}
