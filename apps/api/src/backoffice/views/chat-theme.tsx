'use client'
import { useEffect, useMemo, useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { toast } from 'sonner'
import { Check, Loader2, RotateCcw, Undo2 } from 'lucide-react'
import { ChatThemePreview } from '@/backoffice/components/chat-theme-preview'
import { PageHeader } from '@/backoffice/components/page-header'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from '@/backoffice/components/ui/alert-dialog'
import { isThemeColor, navyTheme, THEME, THEME_FIELDS, type ThemeField, type ThemeValues } from '@/chat/theme'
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
 * The Navy chat theme of the mobile app, field by field (src/chat/theme.ts), with a chat drawn beside it as the app will show
 * it: the same palette, so a colour that had to be moved to be readable shows as moved.
 */
export function ChatThemeView({ initial }: { initial: ThemeValues }) {
  const router = useRouter()
  const [saved, setSaved] = useState(initial)
  const [v, setV] = useState(initial)
  const [confirmReset, setConfirmReset] = useState(false)
  const [pending, start] = useTransition()
  const dirty = !same(v, saved)
  const changed = useMemo(() => THEME_FIELDS.filter((f) => v[f.key] !== f.def).length, [v])
  const { theme, moved } = useMemo(() => navyTheme(v), [v])
  // leaving with unsaved changes
  useEffect(() => {
    if (!dirty) return
    const warn = (e: BeforeUnloadEvent) => { e.preventDefault() }
    window.addEventListener('beforeunload', warn)
    return () => window.removeEventListener('beforeunload', warn)
  }, [dirty])

  const set = (key: string, value: string) => setV((o) => ({ ...o, [key]: value }))
  const save = () => start(async () => {
    const r = await saveChatTheme(v)
    if (!r.ok) { toast.error(r.error); return }
    setSaved(v); toast.success('Navy theme saved. The app shows it the next time it is opened.'); router.refresh()
  })

  return (
    <div>
      <PageHeader
        title="Chat theme"
        description="The colours of the Navy chat theme in the mobile app. Members who chose Navy see your colours the next time they open the app; the other themes stay as they are."
      >
        <Button type="button" variant="ghost" disabled={pending || !changed} onClick={() => setConfirmReset(true)}><RotateCcw />Back to defaults</Button>
        <Button type="button" variant="outline" disabled={pending || !dirty} onClick={() => setV(saved)}><Undo2 />Undo changes</Button>
        <Button type="button" disabled={pending || !dirty} onClick={save}>{pending ? <Loader2 className="animate-spin" /> : <Check />}Save theme</Button>
      </PageHeader>
      <p className="-mt-3 mb-5 text-sm text-muted-foreground">
        {dirty ? 'Unsaved changes: the preview shows them, the app doesn’t yet.' : changed ? `${changed} value${changed === 1 ? '' : 's'} changed from the original theme.` : 'The original theme, unchanged.'}
      </p>

      <div className="grid items-start gap-6 xl:grid-cols-[minmax(0,1fr)_minmax(0,1.15fr)]">
        <div className="flex min-w-0 flex-col gap-6">
          {THEME.map((sec) => (
            <Card key={sec.id}>
              <CardHeader><CardTitle>{sec.title}</CardTitle><CardDescription>{sec.description}</CardDescription></CardHeader>
              <CardContent className="grid gap-x-6 gap-y-4 sm:grid-cols-2">
                {sec.fields.map((f) => <Field key={f.key} f={f} value={v[f.key]} moved={moved.includes(f.key)} onChange={(x) => set(f.key, x)} />)}
              </CardContent>
            </Card>
          ))}
        </div>

        <div className="xl:sticky xl:top-20">
          <Card>
            <CardHeader><CardTitle>Preview</CardTitle><CardDescription>A chat in the Navy theme, as the app draws it.</CardDescription></CardHeader>
            <CardContent><ChatThemePreview theme={theme} /></CardContent>
          </Card>
        </div>
      </div>

      <AlertDialog open={confirmReset} onOpenChange={setConfirmReset}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Back to the original theme?</AlertDialogTitle>
            <AlertDialogDescription>Every value goes back to the original Navy theme. Nothing changes in the app until you save.</AlertDialogDescription>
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

/** One value: a colour or a choice, with a reset to the original when changed. `moved`: it could not be read as picked. */
function Field({ f, value, moved, onChange }: { f: ThemeField; value: string; moved: boolean; onChange: (v: string) => void }) {
  const id = 'th' + f.key.replace(/[^a-z0-9]/gi, '')
  const isDef = value === f.def
  const label = (
    <div className="flex items-baseline gap-2">
      <label htmlFor={id} className="text-sm font-medium">{f.label}</label>
      {!isDef && <span className="size-1.5 shrink-0 translate-y-[-2px] rounded-full bg-primary" aria-label="changed" />}
      {!isDef && <button type="button" className="ml-auto text-xs text-muted-foreground underline-offset-2 hover:text-foreground hover:underline" onClick={() => onChange(f.def)}>Reset</button>}
    </div>
  )
  const hint = moved
    ? <p className="text-xs text-amber-700 dark:text-amber-400">Hard to read next to the other colours: the app uses a nearby one (see the preview).</p>
    : f.hint && <p className="text-xs text-muted-foreground">{f.hint}</p>
  if (f.type === 'color') return <ColorField id={id} label={label} hint={hint} value={value} onChange={onChange} />
  return (
    <div className="grid content-start gap-1.5">
      {label}
      <Select value={value} onValueChange={onChange}>
        <SelectTrigger id={id} className="w-full"><SelectValue /></SelectTrigger>
        <SelectContent>{f.options.map((o) => <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>)}</SelectContent>
      </Select>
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
    <div className="grid content-start gap-1.5">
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
