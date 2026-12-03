import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { ChatThemeView } from '@/backoffice/views/chat-theme'
import { themeValues } from '@/chat/theme'

export const metadata: Metadata = { title: 'Chat theme' }
export const dynamic = 'force-dynamic'

export default async function ChatThemePage() {
  await requireUser('moderator')
  const payload = await payloadClient()
  const [chat, lang] = await Promise.all([
    payload.findGlobal({ slug: 'chat-settings', depth: 0 }),
    payload.find({ collection: 'languages', where: { isDefault: { equals: true } }, limit: 1, depth: 0 }),
  ])
  return <ChatThemeView initial={themeValues(chat.chatTheme)} locale={lang.docs[0]?.code || 'en'} />
}
