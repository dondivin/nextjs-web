'use server'
import sharp from 'sharp'
import { revalidatePath } from 'next/cache'
import { actionUser, payloadClient, run } from '@/backoffice/lib/server'
import { bioSchema, type BioForm } from '@/backoffice/lib/forms'
import { dropMedia } from '@/chat/avatar'

/*
 * Biography page (/<locale>/about) — back office → Biography (views/biography.tsx), editors.
 * Texts, sections, contacts and photo captions are saved with Save (saveBiography). Photos are saved at once:
 * the portrait (setBioPortrait) and gallery photos (addBioPhotos / removeBioPhoto); a replaced or removed photo is
 * deleted from storage. Uploaded photos: longest side ≤ 1600 px, WebP, EXIF (GPS position…) removed.
 */

type Rows = { locale: string; value: string }[]
const clean = (rows: Rows) => rows.map((r) => ({ locale: r.locale, value: r.value.trim() })).filter((r) => r.value)
const idOf = (m: unknown) => (m && typeof m === 'object' && 'id' in m ? String((m as { id: unknown }).id) : m ? String(m) : null)
const MAX_BYTES = 15 * 1024 * 1024
const MAX_PHOTOS = 40

async function storePhoto(file: File, alt: string) {
  if (file.size > MAX_BYTES) throw new Error(`“${file.name}” is over 15 MB.`)
  let data: Buffer
  try {
    data = await sharp(Buffer.from(await file.arrayBuffer()), { limitInputPixels: 80_000_000, animated: false })
      .rotate()
      .resize(1600, 1600, { fit: 'inside', withoutEnlargement: true })
      .webp({ quality: 84 })
      .toBuffer()
  } catch {
    throw new Error(`“${file.name}” can’t be used. Use a JPG, PNG, WebP or HEIC photo.`)
  }
  const payload = await payloadClient()
  const doc = await payload.create({
    collection: 'media',
    overrideAccess: true,
    data: { alt },
    file: { data, mimetype: 'image/webp', name: `bio-${Date.now()}-${Math.random().toString(36).slice(2, 7)}.webp`, size: data.length },
  })
  return String(doc.id)
}

function done() {
  revalidatePath('/admin/biography')
}

export async function saveBiography(input: BioForm) {
  return run(async () => {
    await actionUser('editor')
    const d = bioSchema.parse(input)
    const payload = await payloadClient()
    const b = await payload.findGlobal({ slug: 'biography', depth: 0 })
    await payload.updateGlobal({
      slug: 'biography',
      data: {
        enabled: d.enabled,
        name: d.name,
        fullName: d.fullName,
        headline: clean(d.headline),
        intro: clean(d.intro),
        facts: d.facts.map((f) => ({ label: clean(f.label), value: clean(f.value) })).filter((f) => f.value.length),
        sections: d.sections.map((s) => ({
          slug: s.slug, layout: s.layout, visible: s.visible, title: clean(s.title), body: clean(s.body),
          items: s.items.map((i) => ({ title: clean(i.title), meta: clean(i.meta), text: clean(i.text) })).filter((i) => i.title.length || i.meta.length || i.text.length),
        })),
        contacts: d.contacts.map((c) => ({ kind: c.kind, label: c.label, value: c.value })),
        // the photos stay as they are (added / removed one by one); only their captions come from the form, in order
        photos: (b.photos || []).map((p, i) => ({ image: idOf(p.image), caption: clean(d.captions[i] || []) })),
      } as never,
    })
    done()
  })
}

/** The portrait: a new photo (FormData "file") replaces the old one; null removes it. */
export async function setBioPortrait(fd: FormData | null) {
  return run(async () => {
    await actionUser('editor')
    const payload = await payloadClient()
    const b = await payload.findGlobal({ slug: 'biography', depth: 0 })
    const file = fd?.get('file')
    const id = file instanceof File && file.size > 0 ? await storePhoto(file, 'Biography portrait') : null
    await payload.updateGlobal({ slug: 'biography', data: { photo: id } as never })
    if (b.photo) await dropMedia(payload, b.photo)
    done()
  })
}

/** Gallery: add the photos in FormData "files" (several at once). Returns how many were added. */
export async function addBioPhotos(fd: FormData) {
  return run(async () => {
    await actionUser('editor')
    const files = fd.getAll('files').filter((f): f is File => f instanceof File && f.size > 0)
    if (!files.length) throw new Error('Choose one or more photos.')
    const payload = await payloadClient()
    const b = await payload.findGlobal({ slug: 'biography', depth: 0 })
    const current = (b.photos || []).map((p) => ({ image: idOf(p.image), caption: p.caption || [] }))
    if (current.length + files.length > MAX_PHOTOS) throw new Error(`The gallery holds up to ${MAX_PHOTOS} photos.`)
    const added: string[] = []
    try {
      for (const f of files) added.push(await storePhoto(f, 'Biography photo'))
    } catch (e) {
      for (const id of added) await dropMedia(payload, id)   // all or nothing
      throw e
    }
    await payload.updateGlobal({ slug: 'biography', data: { photos: [...current, ...added.map((image) => ({ image, caption: [] }))] } as never })
    done()
    return added.length
  })
}

/** Gallery: remove the photo at this position (deleted from storage). */
export async function removeBioPhoto(index: number) {
  return run(async () => {
    await actionUser('editor')
    const payload = await payloadClient()
    const b = await payload.findGlobal({ slug: 'biography', depth: 0 })
    const photos = b.photos || []
    if (!Number.isInteger(index) || index < 0 || index >= photos.length) throw new Error('That photo is no longer there. Reload the page.')
    const gone = photos[index]
    await payload.updateGlobal({ slug: 'biography', data: { photos: photos.filter((_, i) => i !== index).map((p) => ({ image: idOf(p.image), caption: p.caption || [] })) } as never })
    await dropMedia(payload, gone.image)
    done()
  })
}
