'use client'
import { useEffect, useMemo, useRef, useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { useSiteUrl } from '@/backoffice/lib/site-url'
import { toast } from 'sonner'
import { formatDistanceToNowStrict } from 'date-fns'
import { ArrowDown, ArrowUp, ExternalLink, ImagePlus, ImageUp, Languages, Loader2, Pencil, Plus, Trash2 } from 'lucide-react'
import { PageHeader } from '@/backoffice/components/page-header'
import { Card, CardAction, CardContent, CardDescription, CardHeader, CardTitle } from '@/backoffice/components/ui/card'
import { Badge } from '@/backoffice/components/ui/badge'
import { Button } from '@/backoffice/components/ui/button'
import { Input } from '@/backoffice/components/ui/input'
import { Label } from '@/backoffice/components/ui/label'
import { Switch } from '@/backoffice/components/ui/switch'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/backoffice/components/ui/select'
import { Sheet, SheetContent, SheetDescription, SheetFooter, SheetHeader, SheetTitle } from '@/backoffice/components/ui/sheet'
import { LocalizedInput, type Lang } from '@/backoffice/components/localized-input'
import type { BioForm, BioItemForm, BioSectionForm, Localized } from '@/backoffice/lib/forms'
import { addBioPhotos, removeBioPhoto, saveBiography, setBioPortrait } from '@/backoffice/actions/biography'
import { addLanguage } from '@/backoffice/actions/translations'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/backoffice/components/ui/dialog'

type Layout = BioSectionForm['layout']
/* what each layout shows on the page, and which item fields it uses (labels shown in the editor) */
const LAYOUTS: Record<Layout, { label: string; hint: string; items?: { title?: string; meta?: string; text?: string; add: string } }> = {
  text: { label: 'Text', hint: 'Paragraphs, then the items as a checklist (achievements, objectives…).', items: { title: 'Point', meta: 'Detail (optional)', add: 'Add a point' } },
  timeline: { label: 'Timeline', hint: 'Steps one under the other (education, career…).', items: { title: 'Step', meta: 'Place / period', text: 'Details (a line starting with “- ” is a bullet)', add: 'Add a step' } },
  cards: { label: 'Cards', hint: 'One card each (jobs, activities…).', items: { title: 'Title', meta: 'Detail (period, role…)', text: 'Text (a line starting with “- ” is a bullet)', add: 'Add a card' } },
  chips: { label: 'Tags', hint: 'Short labels side by side (skills, countries…).', items: { title: 'Tag', add: 'Add a tag' } },
  list: { label: 'Label → value', hint: 'Small boxes with a label and a value (family…).', items: { title: 'Label', meta: 'Value', add: 'Add a row' } },
  quotes: { label: 'Quotes', hint: 'Large quotes.', items: { title: 'Quote', meta: 'Author (optional)', add: 'Add a quote' } },
  gallery: { label: 'Gallery', hint: 'The photos from “Gallery” below. Hidden while there are none.' },
  contact: { label: 'Contact', hint: 'The contacts from “Contacts” below, each as a link.' },
}
const KINDS = [['email', 'Email'], ['telegram', 'Telegram'], ['phone', 'Phone'], ['whatsapp', 'WhatsApp'], ['website', 'Website (https://…)']] as const

const same = (a: unknown, b: unknown) => JSON.stringify(a) === JSON.stringify(b)
function move<T>(list: T[], i: number, d: number) { const j = i + d; if (j < 0 || j >= list.length) return list; const c = [...list]; [c[i], c[j]] = [c[j], c[i]]; return c }

export function BiographyView({ initial, languages, hidden, updatedAt, portrait, photos, locale }: {
  initial: BioForm; languages: Lang[]; hidden: string[]; updatedAt: string | null; portrait: string | null; photos: string[]; locale: string
}) {
  const site = useSiteUrl()
  const router = useRouter()
  const [form, setForm] = useState<BioForm>(initial)
  const [saved, setSaved] = useState<BioForm>(initial)
  const [pending, start] = useTransition()
  const [editing, setEditing] = useState<number | null>(null)
  const emptyL = (): Localized => languages.map((l) => ({ locale: l.code, value: '' }))
  const show = (v: Localized) => v.find((r) => r.locale === locale && r.value)?.value || v.find((r) => r.value)?.value || ''
  const set = <K extends keyof BioForm>(k: K, v: BioForm[K]) => setForm((f) => ({ ...f, [k]: v }))
  const dirty = !same(form, saved)

  // photos are uploaded straight away: keep one caption per photo
  useEffect(() => {
    setForm((f) => (f.captions.length === photos.length ? f : { ...f, captions: photos.map((_, i) => f.captions[i] || emptyL()) }))
    setSaved((f) => (f.captions.length === photos.length ? f : { ...f, captions: photos.map((_, i) => f.captions[i] || emptyL()) }))
  }, [photos.length]) // eslint-disable-line react-hooks/exhaustive-deps

  function save() {
    start(async () => {
      const r = await saveBiography(form)
      if (r.ok) { toast.success(form.enabled ? 'Saved. The page shows the new content now.' : 'Saved. (The page is switched off.)'); setSaved(form); router.refresh() }
      else toast.error(r.error)
    })
  }

  const sec = (i: number, patch: Partial<BioSectionForm>) => set('sections', form.sections.map((s, k) => (k === i ? { ...s, ...patch } : s)))

  return (
    <div className="flex flex-col gap-6">
      <PageHeader title="Biography" description={dirty ? 'Unsaved changes' : updatedAt ? `Saved ${formatDistanceToNowStrict(new Date(updatedAt), { addSuffix: true })}` : 'The owner’s page on the site'}>
        <Button variant="outline" asChild><a href={`${site}/${locale}/about`} target="_blank" rel="noopener"><ExternalLink />View page</a></Button>
        <Button onClick={save} disabled={pending || !dirty}>{pending && <Loader2 className="animate-spin" />}Save</Button>
      </PageHeader>

      <LanguagesBar languages={languages} hidden={hidden} onAdded={() => router.refresh()} />

      <Card>
        <CardHeader>
          <CardTitle>Profile</CardTitle>
          <CardDescription>The top of the page: photo, name and introduction. Each text has a box per language (empty = the default language is shown).</CardDescription>
          <CardAction>
            <label className="flex items-center gap-2 text-sm font-medium">On the site <Switch checked={form.enabled} onCheckedChange={(v) => set('enabled', v)} /></label>
          </CardAction>
        </CardHeader>
        <CardContent className="grid gap-6 md:grid-cols-[200px_1fr]">
          <Portrait url={portrait} onChanged={() => router.refresh()} />
          <div className="grid gap-5">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="grid gap-2"><Label htmlFor="bio-name">Professional name</Label><Input id="bio-name" value={form.name} maxLength={80} onChange={(e) => set('name', e.target.value)} /></div>
              <div className="grid gap-2"><Label htmlFor="bio-full">Full name</Label><Input id="bio-full" value={form.fullName} maxLength={120} onChange={(e) => set('fullName', e.target.value)} /></div>
            </div>
            <div className="grid gap-2"><Label>Headline</Label><LocalizedInput label="Headline" value={form.headline} onChange={(v) => set('headline', v)} languages={languages} /></div>
            <div className="grid gap-2"><Label>Introduction</Label><LocalizedInput label="Introduction" textarea value={form.intro} onChange={(v) => set('intro', v)} languages={languages} /></div>
          </div>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Facts</CardTitle>
          <CardDescription>Small boxes next to the photo (born, country, province…).</CardDescription>
          <CardAction><Button variant="outline" size="sm" onClick={() => set('facts', [...form.facts, { label: emptyL(), value: emptyL() }])}><Plus />Add a fact</Button></CardAction>
        </CardHeader>
        <CardContent className="grid gap-3">
          {form.facts.length === 0 && <p className="text-sm text-muted-foreground">No facts.</p>}
          {form.facts.map((f, i) => (
            <div key={i} className="grid gap-3 rounded-lg border p-3 sm:grid-cols-[1fr_1fr_auto]">
              <div className="grid gap-1.5"><Label className="text-xs text-muted-foreground">Label</Label><LocalizedInput label={`Fact ${i + 1} label`} value={f.label} onChange={(v) => set('facts', form.facts.map((x, k) => (k === i ? { ...x, label: v } : x)))} languages={languages} /></div>
              <div className="grid gap-1.5"><Label className="text-xs text-muted-foreground">Value</Label><LocalizedInput label={`Fact ${i + 1} value`} value={f.value} onChange={(v) => set('facts', form.facts.map((x, k) => (k === i ? { ...x, value: v } : x)))} languages={languages} /></div>
              <RowTools i={i} n={form.facts.length} onMove={(d) => set('facts', move(form.facts, i, d))} onRemove={() => set('facts', form.facts.filter((_, k) => k !== i))} label={show(f.label) || 'fact'} />
            </div>
          ))}
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Sections</CardTitle>
          <CardDescription>The page’s sections, in this order (each also gets a link in the page’s top bar). Switch one off to hide it without losing it.</CardDescription>
          <CardAction>
            <Button variant="outline" size="sm" onClick={() => { set('sections', [...form.sections, { slug: `section-${form.sections.length + 1}`, layout: 'text', visible: true, title: emptyL(), body: emptyL(), items: [] }]); setEditing(form.sections.length) }}><Plus />Add a section</Button>
          </CardAction>
        </CardHeader>
        <CardContent className="grid gap-2">
          {form.sections.length === 0 && <p className="text-sm text-muted-foreground">No sections yet.</p>}
          {form.sections.map((s, i) => (
            <div key={i} className="flex items-center gap-3 rounded-lg border px-3 py-2">
              <Switch checked={s.visible} onCheckedChange={(v) => sec(i, { visible: v })} aria-label={`Show “${show(s.title) || s.slug}”`} />
              <button type="button" className="min-w-0 flex-1 text-left" onClick={() => setEditing(i)}>
                <div className={'truncate text-sm font-medium' + (s.visible ? '' : ' text-muted-foreground line-through')}>{show(s.title) || <span className="italic text-muted-foreground">Untitled</span>}</div>
                <div className="text-xs text-muted-foreground">#{s.slug} · {LAYOUTS[s.layout].label}{LAYOUTS[s.layout].items ? ` · ${s.items.length} item${s.items.length === 1 ? '' : 's'}` : ''}</div>
              </button>
              <Button variant="ghost" size="icon-sm" aria-label={`Edit “${show(s.title) || s.slug}”`} onClick={() => setEditing(i)}><Pencil /></Button>
              <RowTools i={i} n={form.sections.length} onMove={(d) => set('sections', move(form.sections, i, d))} onRemove={() => set('sections', form.sections.filter((_, k) => k !== i))} label={show(s.title) || s.slug} />
            </div>
          ))}
        </CardContent>
      </Card>

      <Gallery photos={photos} captions={form.captions} languages={languages} onCaption={(i, v) => set('captions', form.captions.map((c, k) => (k === i ? v : c)))}
        onRemoved={(i) => { setForm((f) => ({ ...f, captions: f.captions.filter((_, k) => k !== i) })); setSaved((f) => ({ ...f, captions: f.captions.filter((_, k) => k !== i) })); router.refresh() }}
        onAdded={() => router.refresh()} />

      <Card>
        <CardHeader>
          <CardTitle>Contacts</CardTitle>
          <CardDescription>Shown in the “Contact” section. Email, Telegram (@name), phone and WhatsApp numbers become links people can tap.</CardDescription>
          <CardAction><Button variant="outline" size="sm" onClick={() => set('contacts', [...form.contacts, { kind: 'phone', label: '', value: '' }])}><Plus />Add a contact</Button></CardAction>
        </CardHeader>
        <CardContent className="grid gap-2">
          {form.contacts.length === 0 && <p className="text-sm text-muted-foreground">No contacts.</p>}
          {form.contacts.map((c, i) => {
            const up = (patch: Partial<BioForm['contacts'][number]>) => set('contacts', form.contacts.map((x, k) => (k === i ? { ...x, ...patch } : x)))
            return (
              <div key={i} className="grid items-center gap-2 rounded-lg border p-2 sm:grid-cols-[150px_1fr_1.4fr_auto]">
                <Select value={c.kind} onValueChange={(v) => up({ kind: v as typeof c.kind })}>
                  <SelectTrigger className="w-full" aria-label="Kind"><SelectValue /></SelectTrigger>
                  <SelectContent>{KINDS.map(([v, l]) => <SelectItem key={v} value={v}>{l}</SelectItem>)}</SelectContent>
                </Select>
                <Input value={c.label} placeholder="Label (e.g. Lumitel Burundi)" aria-label="Label" maxLength={60} onChange={(e) => up({ label: e.target.value })} />
                <Input value={c.value} placeholder={c.kind === 'email' ? 'name@example.com' : c.kind === 'telegram' ? '@name' : c.kind === 'website' ? 'https://…' : '+257 …'} aria-label="Value" maxLength={200} aria-invalid={!c.value.trim()} onChange={(e) => up({ value: e.target.value })} />
                <RowTools i={i} n={form.contacts.length} onMove={(d) => set('contacts', move(form.contacts, i, d))} onRemove={() => set('contacts', form.contacts.filter((_, k) => k !== i))} label={c.label || c.value || 'contact'} />
              </div>
            )
          })}
        </CardContent>
      </Card>

      {editing !== null && form.sections[editing] && (
        <SectionSheet s={form.sections[editing]} languages={languages} emptyL={emptyL} onChange={(patch) => sec(editing, patch)} onClose={() => setEditing(null)} />
      )}
    </div>
  )
}

function RowTools({ i, n, onMove, onRemove, label }: { i: number; n: number; onMove: (d: number) => void; onRemove: () => void; label: string }) {
  return (
    <div className="flex items-center gap-0.5 self-start sm:self-center">
      <Button variant="ghost" size="icon-sm" disabled={i === 0} aria-label={`Move “${label}” up`} onClick={() => onMove(-1)}><ArrowUp /></Button>
      <Button variant="ghost" size="icon-sm" disabled={i === n - 1} aria-label={`Move “${label}” down`} onClick={() => onMove(1)}><ArrowDown /></Button>
      <Button variant="ghost" size="icon-sm" aria-label={`Remove “${label}”`} onClick={onRemove}><Trash2 /></Button>
    </div>
  )
}

function SectionSheet({ s, languages, emptyL, onChange, onClose }: { s: BioSectionForm; languages: Lang[]; emptyL: () => Localized; onChange: (p: Partial<BioSectionForm>) => void; onClose: () => void }) {
  const L = LAYOUTS[s.layout], F = L.items
  const item = (i: number, patch: Partial<BioItemForm>) => onChange({ items: s.items.map((x, k) => (k === i ? { ...x, ...patch } : x)) })
  const slugOk = /^[a-z0-9-]+$/.test(s.slug)
  return (
    <Sheet open onOpenChange={(o) => !o && onClose()}>
      <SheetContent className="w-full overflow-y-auto sm:max-w-2xl">
        <SheetHeader>
          <SheetTitle>Section</SheetTitle>
          <SheetDescription>Changes apply to the form at once; press Save at the top of the page to publish them.</SheetDescription>
        </SheetHeader>
        <div className="grid gap-5 px-4 pb-4">
          <div className="grid gap-3 sm:grid-cols-2">
            <div className="grid gap-2">
              <Label htmlFor="sec-slug">Anchor</Label>
              <Input id="sec-slug" value={s.slug} maxLength={40} aria-invalid={!slugOk} onChange={(e) => onChange({ slug: e.target.value.toLowerCase().replace(/[^a-z0-9-]/g, '-') })} />
              <p className="text-xs text-muted-foreground">In the address: /about#bio-{s.slug || '…'}</p>
            </div>
            <div className="grid gap-2">
              <Label>Layout</Label>
              <Select value={s.layout} onValueChange={(v) => onChange({ layout: v as Layout })}>
                <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                <SelectContent>{(Object.keys(LAYOUTS) as Layout[]).map((k) => <SelectItem key={k} value={k}>{LAYOUTS[k].label}</SelectItem>)}</SelectContent>
              </Select>
              <p className="text-xs text-muted-foreground">{L.hint}</p>
            </div>
          </div>
          <div className="grid gap-2"><Label>Title</Label><LocalizedInput label="Section title" value={s.title} onChange={(v) => onChange({ title: v })} languages={languages} /></div>
          <div className="grid gap-2"><Label>Text <span className="font-normal text-muted-foreground">(a blank line starts a new paragraph)</span></Label><LocalizedInput label="Section text" textarea optional value={s.body} onChange={(v) => onChange({ body: v })} languages={languages} /></div>
          {F ? (
            <div className="grid gap-3">
              <div className="flex items-center justify-between">
                <Label>Items</Label>
                <Button variant="outline" size="sm" onClick={() => onChange({ items: [...s.items, { title: emptyL(), meta: emptyL(), text: emptyL() }] })}><Plus />{F.add}</Button>
              </div>
              {s.items.length === 0 && <p className="text-sm text-muted-foreground">None yet.</p>}
              {s.items.map((it, i) => (
                <div key={i} className="grid gap-3 rounded-lg border p-3">
                  <div className="flex items-center justify-between">
                    <Badge variant="secondary">{i + 1}</Badge>
                    <RowTools i={i} n={s.items.length} onMove={(d) => onChange({ items: move(s.items, i, d) })} onRemove={() => onChange({ items: s.items.filter((_, k) => k !== i) })} label={`item ${i + 1}`} />
                  </div>
                  {F.title && <div className="grid gap-1.5"><Label className="text-xs text-muted-foreground">{F.title}</Label><LocalizedInput label={`${F.title} ${i + 1}`} value={it.title} onChange={(v) => item(i, { title: v })} languages={languages} /></div>}
                  {F.meta && <div className="grid gap-1.5"><Label className="text-xs text-muted-foreground">{F.meta}</Label><LocalizedInput label={`${F.meta} ${i + 1}`} optional value={it.meta} onChange={(v) => item(i, { meta: v })} languages={languages} /></div>}
                  {F.text && <div className="grid gap-1.5"><Label className="text-xs text-muted-foreground">{F.text}</Label><LocalizedInput label={`Text ${i + 1}`} textarea optional value={it.text} onChange={(v) => item(i, { text: v })} languages={languages} /></div>}
                </div>
              ))}
            </div>
          ) : null}
        </div>
        <SheetFooter className="mt-auto border-t"><Button onClick={onClose} disabled={!slugOk}>Done</Button></SheetFooter>
      </SheetContent>
    </Sheet>
  )
}

function Portrait({ url, onChanged }: { url: string | null; onChanged: () => void }) {
  const ref = useRef<HTMLInputElement>(null)
  const [pending, start] = useTransition()
  function upload(file: File | null) {
    start(async () => {
      const fd = file ? new FormData() : null
      if (fd && file) fd.append('file', file)
      const r = await setBioPortrait(fd)
      if (r.ok) { toast.success(file ? 'Photo updated' : 'Photo removed'); onChanged() } else toast.error(r.error)
      if (ref.current) ref.current.value = ''
    })
  }
  return (
    <div className="grid content-start gap-2">
      <div className="relative aspect-[4/5] overflow-hidden rounded-xl border bg-muted">
        {url ? <img src={url} alt="Portrait" className="size-full object-cover" /> : <div className="grid size-full place-items-center text-sm text-muted-foreground">No photo</div>}
        {pending && <div className="absolute inset-0 grid place-items-center bg-background/60"><Loader2 className="animate-spin" /></div>}
      </div>
      <input ref={ref} type="file" accept="image/*" className="hidden" onChange={(e) => upload(e.target.files?.[0] || null)} />
      <Button variant="outline" size="sm" disabled={pending} onClick={() => ref.current?.click()}><ImageUp />{url ? 'Change photo' : 'Upload photo'}</Button>
      {url && <Button variant="ghost" size="sm" disabled={pending} onClick={() => upload(null)}><Trash2 />Remove</Button>}
    </div>
  )
}

function Gallery({ photos, captions, languages, onCaption, onRemoved, onAdded }: {
  photos: string[]; captions: Localized[]; languages: Lang[]; onCaption: (i: number, v: Localized) => void; onRemoved: (i: number) => void; onAdded: () => void
}) {
  const ref = useRef<HTMLInputElement>(null)
  const [pending, start] = useTransition()
  const empty = useMemo(() => languages.map((l) => ({ locale: l.code, value: '' })), [languages])
  function add(files: FileList | null) {
    if (!files?.length) return
    start(async () => {
      const fd = new FormData()
      Array.from(files).forEach((f) => fd.append('files', f))
      const r = await addBioPhotos(fd)
      if (r.ok) { toast.success(r.data === 1 ? 'Photo added' : `${r.data} photos added`); onAdded() } else toast.error(r.error)
      if (ref.current) ref.current.value = ''
    })
  }
  function remove(i: number) {
    start(async () => {
      const r = await removeBioPhoto(i)
      if (r.ok) { toast.success('Photo removed'); onRemoved(i) } else toast.error(r.error)
    })
  }
  return (
    <Card>
      <CardHeader>
        <CardTitle>Gallery</CardTitle>
        <CardDescription>Photos for a “Gallery” section (saved as soon as they’re added; location data is removed). Captions are saved with the Save button.</CardDescription>
        <CardAction>
          <input ref={ref} type="file" accept="image/*" multiple className="hidden" onChange={(e) => add(e.target.files)} />
          <Button variant="outline" size="sm" disabled={pending} onClick={() => ref.current?.click()}>{pending ? <Loader2 className="animate-spin" /> : <ImagePlus />}Add photos</Button>
        </CardAction>
      </CardHeader>
      <CardContent>
        {photos.length === 0 ? <p className="text-sm text-muted-foreground">No photos yet.</p> : (
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {photos.map((u, i) => (
              <div key={u + i} className="grid gap-2 rounded-lg border p-2">
                <div className="relative aspect-[4/3] overflow-hidden rounded-md bg-muted">
                  {u ? <img src={u} alt="" className="size-full object-cover" /> : null}
                  <Button variant="secondary" size="icon-sm" className="absolute top-2 right-2" disabled={pending} aria-label={`Remove photo ${i + 1}`} onClick={() => remove(i)}><Trash2 /></Button>
                </div>
                <LocalizedInput label={`Caption ${i + 1}`} optional placeholder="Caption (optional)" value={captions[i] || empty} onChange={(v) => onCaption(i, v)} languages={languages} />
              </div>
            ))}
          </div>
        )}
      </CardContent>
    </Card>
  )
}

/* The languages the biography is written in (one box per language in every text). A language added here is the site's
   language (same as Translations → Add language): it starts hidden on the site, so the biography can be written in it
   first; switch it on in Translations → Languages when the site's texts are translated too. */
const PRESETS = [{ code: 'rn', name: 'Kirundi', nativeName: 'Ikirundi' }, { code: 'sw', name: 'Swahili', nativeName: 'Kiswahili' }, { code: 'rw', name: 'Kinyarwanda', nativeName: 'Ikinyarwanda' }]

function LanguagesBar({ languages, hidden, onAdded }: { languages: Lang[]; hidden: string[]; onAdded: () => void }) {
  const [open, setOpen] = useState(false)
  const [f, setF] = useState({ code: '', name: '', nativeName: '' })
  const [pending, start] = useTransition()
  const have = new Set(languages.map((l) => l.code))
  function submit(e: React.FormEvent) {
    e.preventDefault()
    start(async () => {
      const r = await addLanguage({ ...f, dir: 'ltr' })
      if (!r.ok) { toast.error(r.error); return }
      toast.success(`${f.nativeName || f.name} added: every text below now has a ${f.code.toUpperCase()} box. It stays hidden on the site until you switch it on in Translations.`)
      setF({ code: '', name: '', nativeName: '' }); setOpen(false); onAdded()
    })
  }
  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2"><Languages className="size-4" />Languages</CardTitle>
        <CardDescription>Every text below has one box per language. Add a language to write the biography in it too.</CardDescription>
        <CardAction><Button variant="outline" size="sm" onClick={() => setOpen(true)}><Plus />Add a language</Button></CardAction>
      </CardHeader>
      <CardContent className="flex flex-wrap gap-2">
        {languages.map((l) => (
          <Badge key={l.code} variant={hidden.includes(l.code) ? 'outline' : 'secondary'} className="gap-1.5 py-1">
            <span className="font-mono uppercase">{l.code}</span>{l.name}{l.isDefault ? ' · default' : ''}{hidden.includes(l.code) ? ' · hidden on the site' : ''}
          </Badge>
        ))}
      </CardContent>
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent>
          <form onSubmit={submit} className="grid gap-4">
            <DialogHeader>
              <DialogTitle>Add a language</DialogTitle>
              <DialogDescription>It’s added to the whole site but stays hidden there, so you can write the biography (and translate the site’s texts in Translations) before visitors see it.</DialogDescription>
            </DialogHeader>
            <div className="flex flex-wrap gap-2">
              {PRESETS.filter((p) => !have.has(p.code)).map((p) => (
                <Button key={p.code} type="button" variant="secondary" size="sm" onClick={() => setF(p)}>{p.nativeName}</Button>
              ))}
            </div>
            <div className="grid grid-cols-3 gap-3">
              <div className="grid gap-2"><Label htmlFor="bl-code">Code</Label><Input id="bl-code" placeholder="rn" required value={f.code} onChange={(e) => setF({ ...f, code: e.target.value })} /></div>
              <div className="col-span-2 grid gap-2"><Label htmlFor="bl-name">Name in English</Label><Input id="bl-name" placeholder="Kirundi" required value={f.name} onChange={(e) => setF({ ...f, name: e.target.value })} /></div>
            </div>
            <div className="grid gap-2"><Label htmlFor="bl-native">Name in the language</Label><Input id="bl-native" placeholder="Ikirundi" required value={f.nativeName} onChange={(e) => setF({ ...f, nativeName: e.target.value })} /></div>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setOpen(false)}>Cancel</Button>
              <Button type="submit" disabled={pending}>{pending && <Loader2 className="animate-spin" />}Add</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </Card>
  )
}
