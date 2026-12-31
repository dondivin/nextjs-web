import type { Metadata } from 'next'
import { redirect } from 'next/navigation'
import { InvitePage, inviteMetadata } from '@/invite/invite-page'

export const dynamic = 'force-dynamic'

type Params = { params: Promise<{ locale: string; room?: string[] }> }

/** the token of an invite link (/<locale>/chat/join-<token>), the only chat address that still has a page */
const tokenOf = (room?: string[]) => (room?.length === 1 && /^join-([\w-]{6,})$/.exec(room[0])?.[1]) || null

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { locale, room } = await params, token = tokenOf(room)
  return token ? inviteMetadata(locale, token) : {}
}

/**
 * The website's chat is closed: the chat lives in the mobile app now. A group's invite link shows the group and how to get the
 * app; every other old chat address (/<locale>/chat, a room, a group) lands on the home page's "Get the app" section.
 */
export default async function ChatPage({ params }: Params) {
  const { locale, room } = await params, token = tokenOf(room)
  if (!token) redirect(`/${locale}#app`)
  return <InvitePage locale={locale} token={token} />
}
