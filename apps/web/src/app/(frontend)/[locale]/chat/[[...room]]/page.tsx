import type { Metadata } from 'next'
import { getRoomCard, getSite } from '@/web/api'
import { renderSite } from '@/site/render-site'
import { siteMetadata } from '@/lib/site-metadata'

export const dynamic = 'force-dynamic'

type Params = { params: Promise<{ locale: string; room?: string[] }> }

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { locale, room } = await params
  const data = await getSite(locale)
  if (!data) return {}
  const s = data.cfg.strings, siteName = data.cfg.siteName
  const slug = room?.[0] ? decodeURIComponent(room[0]) : ''
  let title = `${s['chat.title'] || 'Chat'} · ${siteName}`
  let description = s['lounge.info'] || ''
  let image: { url: string; width?: number; height?: number } | null = null

  // a group's link (g-<id>) or an invite link (join-<token>): show that group, like a WhatsApp group link — the API only
  // gives a card for a public group or an invite link; a hidden / members-only group never reveals its name or picture
  try {
    const card = slug ? await getRoomCard(slug) : null
    if (card) {
      title = `${card.name} · ${siteName}`
      if (card.description) description = card.description
      image = card.image
    }
  } catch { /* fall back to the community card */ }

  // conversations change all the time and some are private: keep chat pages out of search results
  return siteMetadata(data.brand, { title, description, path: '/' + locale + '/chat' + (slug ? '/' + encodeURIComponent(slug) : ''), siteName, locale, image, index: false })
}

/** /<locale>/chat (room list) and /<locale>/chat/<room> (lounge, a match id, g-<id>, pm-<id>, sup-<id>, support). */
export default async function ChatPage({ params }: Params) {
  const { locale, room } = await params
  return renderSite(locale, { room: room?.[0] ? decodeURIComponent(room[0]) : null })
}
