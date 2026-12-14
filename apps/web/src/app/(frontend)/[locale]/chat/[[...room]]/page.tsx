import { redirect } from 'next/navigation'

export const dynamic = 'force-dynamic'

type Params = { params: Promise<{ locale: string; room?: string[] }> }

/**
 * The website's chat is closed: the chat lives in the mobile app now. Every old chat address (/<locale>/chat, a room,
 * a group or invite link shared earlier) lands on the home page's "Get the app" section instead.
 */
export default async function ChatPage({ params }: Params) {
  const { locale } = await params
  redirect(`/${locale}#app`)
}
