import type { Payload } from 'payload'
import { pickLocalized, type LocalizedValue } from '../fields/localizedText'

/*
 * The biography page's content in one language (falls back to the default language per text), ready to render.
 * Anything empty is left out: an item without text, a section with nothing to show (a gallery without photos…),
 * a contact without a value. Disabled (back office switch) → null: no page, no menu link.
 */
export type BioLine = { bullet: boolean; text: string }
export type BioItem = { title: string; meta: string; lines: BioLine[] }
export type BioSection = { slug: string; layout: string; title: string; paras: string[]; items: BioItem[] }
export type BioPhoto = { url: string; w: number; h: number; caption: string }
export type BioContact = { kind: string; label: string; value: string; href: string | null }
export type BioView = {
  name: string; fullName: string; photo: BioPhoto | null; headline: string; intro: string[]
  facts: { label: string; value: string }[]; sections: BioSection[]; photos: BioPhoto[]; contacts: BioContact[]
}

const paras = (t: string) => t.split(/\n\s*\n/).map((p) => p.trim()).filter(Boolean)
const lines = (t: string): BioLine[] => t.split('\n').map((l) => l.trim()).filter(Boolean).map((l) => (/^[-•]\s+/.test(l) ? { bullet: true, text: l.replace(/^[-•]\s+/, '') } : { bullet: false, text: l }))
const slugOf = (s: string) => s.toLowerCase().replace(/[^a-z0-9-]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40) || 'section'

type Media = { url?: string | null; width?: number | null; height?: number | null } | string | null | undefined
const media = (m: Media, caption = ''): BioPhoto | null => (m && typeof m === 'object' && m.url ? { url: m.url, w: m.width || 0, h: m.height || 0, caption } : null)

/** A link for a contact (only safe kinds of links; anything odd stays plain text). */
export function contactHref(kind: string, value: string): string | null {
  const v = value.trim()
  const digits = v.replace(/[^\d+]/g, '')
  if (kind === 'email') return /^[^\s@<>"]+@[^\s@<>"]+\.[a-z]{2,}$/i.test(v) ? 'mailto:' + v : null
  if (kind === 'telegram') { const h = v.replace(/^@|^https?:\/\/t\.me\//i, ''); return /^[a-z0-9_]{4,32}$/i.test(h) ? 'https://t.me/' + h : null }
  if (kind === 'phone') return /^\+?\d{6,15}$/.test(digits) ? 'tel:' + digits : null
  if (kind === 'whatsapp') return /^\+?\d{6,15}$/.test(digits) ? 'https://wa.me/' + digits.replace('+', '') : null
  if (kind === 'website') return /^https:\/\/[^\s<>"]+$/i.test(v) ? v : null
  return null
}

export async function loadBio(payload: Payload, locale: string, def: string): Promise<BioView | null> {
  const b = await payload.findGlobal({ slug: 'biography', depth: 1, overrideAccess: true })
  if (!b.enabled) return null
  const T = (v: LocalizedValue) => pickLocalized(v, locale, def).trim()
  const photos = (b.photos || []).map((p) => media(p.image as Media, T(p.caption))).filter((p): p is BioPhoto => !!p)
  const contacts = (b.contacts || []).filter((c) => c.value && c.value.trim()).map((c) => ({ kind: c.kind, label: (c.label || '').trim(), value: c.value.trim(), href: contactHref(c.kind, c.value) }))
  const sections = (b.sections || []).filter((s) => s.visible !== false).map((s) => ({
    slug: slugOf(s.slug || ''),
    layout: s.layout || 'text',
    title: T(s.title),
    paras: paras(T(s.body)),
    items: (s.items || []).map((i) => ({ title: T(i.title), meta: T(i.meta), lines: lines(T(i.text)) })).filter((i) => i.title || i.meta || i.lines.length),
  })).filter((s) => (s.layout === 'gallery' ? photos.length > 0 : s.layout === 'contact' ? contacts.length > 0 : s.paras.length > 0 || s.items.length > 0))
  return {
    name: (b.name || '').trim(),
    fullName: (b.fullName || '').trim(),
    photo: media(b.photo as Media),
    headline: T(b.headline),
    intro: paras(T(b.intro)),
    facts: (b.facts || []).map((f) => ({ label: T(f.label), value: T(f.value) })).filter((f) => f.value),
    sections,
    photos,
    contacts,
  }
}
