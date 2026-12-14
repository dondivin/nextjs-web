import type { Metadata } from 'next'
import { requireUser, payloadClient } from '@/backoffice/lib/server'
import { EmailView } from '@/backoffice/views/email-settings'
import { mailConfig, nodemailer, storedMailSettings, testMailOn } from '@/chat/mail'
import { encryptionOn } from '@/chat/crypto'

export const metadata: Metadata = { title: 'Email' }
export const dynamic = 'force-dynamic'

export default async function EmailPage() {
  const user = await requireUser('owner')
  const payload = await payloadClient()
  const [s, c] = await Promise.all([storedMailSettings(payload), mailConfig(payload)])
  return (
    <EmailView
      initial={{
        enabled: s.enabled !== false, host: s.host || '', port: Number(s.port) || 587,
        security: s.security === 'ssl' || s.security === 'none' ? s.security : 'starttls',
        user: s.user || '', password: '', fromName: s.fromName || '', fromAddress: s.fromAddress || '', replyTo: s.replyTo || '',
      }}
      hasPassword={!!s.password}
      status={{
        source: c?.source || null, envHost: c?.source === 'env' ? c.host : null, enabled: !!c?.enabled,
        packageOk: !!nodemailer(), keyOk: encryptionOn(), testMode: testMailOn(),
        lastOkAt: s.lastOkAt || null, lastError: s.lastError || null, lastErrorAt: s.lastErrorAt || null,
      }}
      myEmail={user.email || ''}
    />
  )
}
