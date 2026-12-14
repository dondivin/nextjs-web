import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { fillLanguages } from '@/backoffice/lib/localized'
import { BiographyView } from '@/backoffice/views/biography'
import type { BioForm } from '@/backoffice/lib/forms'

export const metadata: Metadata = { title: 'Biography' }
export const dynamic = 'force-dynamic'

type Rows = { locale?: string | null; value?: string | null }[] | null | undefined
type Media = { id?: unknown; url?: string | null } | string | null | undefined
const url = (m: Media) => (m && typeof m === 'object' && m.url ? m.url : null)

export default async function BiographyPage() {
  await requireUser('editor')
  const payload = await payloadClient()
  const [b, langs] = await Promise.all([
    payload.findGlobal({ slug: 'biography', depth: 1 }),
    payload.find({ collection: 'languages', sort: 'order', pagination: false, depth: 0 }),
  ])
  const languages = langs.docs.map((l) => ({ code: l.code, name: l.nativeName || l.name, isDefault: !!l.isDefault }))
  const L = (rows: Rows) => fillLanguages(rows, languages)
  const initial: BioForm = {
    enabled: !!b.enabled,
    name: b.name || '',
    fullName: b.fullName || '',
    headline: L(b.headline),
    intro: L(b.intro),
    facts: (b.facts || []).map((f) => ({ label: L(f.label), value: L(f.value) })),
    sections: (b.sections || []).map((s) => ({
      slug: s.slug || '', layout: (s.layout || 'text') as BioForm['sections'][number]['layout'], visible: s.visible !== false,
      title: L(s.title), body: L(s.body),
      items: (s.items || []).map((i) => ({ title: L(i.title), meta: L(i.meta), text: L(i.text) })),
    })),
    contacts: (b.contacts || []).map((c) => ({ kind: c.kind, label: c.label || '', value: c.value || '' })),
    captions: (b.photos || []).map((p) => L(p.caption)),
  }
  return (
    <BiographyView
      initial={initial}
      languages={languages}
      hidden={langs.docs.filter((l) => !l.enabled).map((l) => l.code)}
      updatedAt={b.updatedAt || null}
      portrait={url(b.photo as Media)}
      photos={(b.photos || []).map((p) => url(p.image as Media)).map((u) => u || '')}
      locale={languages.find((l) => l.isDefault)?.code || languages[0]?.code || 'en'}
    />
  )
}
