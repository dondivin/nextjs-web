import { getPayload } from 'payload'
import config from '@payload-config'
import { getLanguages, loadSite } from '../i18n/data'
import { getBrand } from './brand'
import { pickLocalized } from '../fields/localizedText'
import { loadBio } from '../site/bio-data'
import { roomSize, roomVisibility } from '../chat/groups'
import type { RoomCard, SitePayload } from '@oddsclub/shared/site-types'

/*
 * What the website (apps/web) reads from the API to draw its pages: public, the same for every visitor, no session.
 * Served by GET /site-api/<action> (src/app/site-api/[action]/route.ts). The website never touches the database.
 */

/** One language's whole page: site config (texts, partners, matches, chat settings…), brand, biography, search text. */
export async function sitePayload(locale: string): Promise<SitePayload | null> {
  const data = await loadSite(locale)
  if (!data) return null
  const payload = await getPayload({ config })
  const [brand, bio, site] = await Promise.all([
    getBrand(payload),
    loadBio(payload, locale, data.defaultLocale),
    payload.findGlobal({ slug: 'site-settings', depth: 0 }),
  ])
  return { ...data, brand, bio, seoDescription: pickLocalized(site.seoDescription, locale, data.defaultLocale) || '' }
}

export { getLanguages }

export async function siteBrand() {
  return getBrand(await getPayload({ config }))
}

/**
 * What the website shows of a chat address, on its invite page and in link previews: a group (g-<id>) or an invite link (join-<token>), like a WhatsApp group link.
 * Only a public group shows its name and picture by its address; an invite link shows its group (the link is the key).
 */
export async function roomCard(slug: string): Promise<RoomCard | null> {
  const payload = await getPayload({ config })
  const m = /^g-([0-9a-f]{24})$/i.exec(slug), j = /^join-([\w-]{6,})$/.exec(slug)
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let doc: any = null
  if (m) doc = await payload.findByID({ collection: 'chat-rooms', id: m[1], depth: 1, overrideAccess: true, disableErrors: true })
  else if (j) doc = (await payload.find({ collection: 'chat-rooms', where: { inviteToken: { equals: j[1] } }, limit: 1, depth: 1, overrideAccess: true })).docs[0] || null
  if (!doc || doc.active === false || !(j || roomVisibility(doc).vis === 'public')) return null
  const photo = doc.photo && typeof doc.photo === 'object' ? doc.photo : null
  return {
    name: String(doc.name || ''),
    description: String(doc.description || ''),
    rules: String(doc.rules || ''),
    kind: doc.kind === 'channel' ? 'channel' : 'group',
    members: await roomSize(payload, doc),
    gradient: doc.gradient || null,
    e2ee: !!doc.e2ee,
    // served as JPEG by /brand/room/<id> (an invite link passes its token: the room may be hidden)
    image: photo?.url ? { url: `/brand/room/${doc.id}?v=${photo.id}` + (j ? '&t=' + encodeURIComponent(j[1]) : ''), width: 600, height: 600 } : null,
  }
}
