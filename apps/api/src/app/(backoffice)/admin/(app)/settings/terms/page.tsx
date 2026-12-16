import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { TermsSettingsView } from '@/backoffice/views/terms-settings'
import { fillLanguages } from '@/backoffice/lib/localized'

export const metadata: Metadata = { title: 'Terms and agreements' }
export const dynamic = 'force-dynamic'

export default async function TermsSettingsPage() {
  await requireUser('moderator')
  const payload = await payloadClient()
  const [chat, langs] = await Promise.all([
    payload.findGlobal({ slug: 'chat-settings', depth: 0 }),
    payload.find({ collection: 'languages', sort: 'order', pagination: false, depth: 0 }),
  ])
  const languages = langs.docs.map((l) => ({ code: l.code, name: l.nativeName || l.name, isDefault: !!l.isDefault }))
  return (
    <TermsSettingsView
      languages={languages}
      updatedAt={chat.updatedAt || null}
      initial={{ rules: (chat.rules || []).map((r) => ({ icon: r.icon || 'shield', title: fillLanguages(r.title, languages), body: fillLanguages(r.body, languages) })) }}
    />
  )
}
