'use server'
import { revalidatePath } from 'next/cache'
import { actionUser, payloadClient, run } from '@/backoffice/lib/server'
import { emailSettingsSchema, type EmailSettingsForm } from '@/backoffice/lib/forms'
import { encryptionOn } from '@/chat/crypto'
import { forgetMailSettings, fromLine, mailConfig, nodemailer, sealMailPassword, storedMailSettings, transportFor, type SmtpConfig } from '@/chat/mail'
import { mailHtml } from '@/chat/mail-template'

/* Settings → Email (owners only): the SMTP server that sends sign-in codes. The password never comes back to the browser. */

function explain(e: unknown) {
  const x = e as { code?: string; responseCode?: number; message?: string }
  if (x?.code === 'EAUTH' || x?.responseCode === 535) return 'the user name or password was refused.'
  if (x?.code === 'ENOTFOUND' || x?.code === 'EDNS') return 'the server name can’t be found.'
  if (x?.code === 'ECONNREFUSED' || x?.code === 'ETIMEDOUT' || x?.code === 'ESOCKET' || x?.code === 'ECONNECTION') return 'the server can’t be reached on that port (check the port and the security setting).'
  if (x?.code === 'ETLS' || /wrong version number|ssl3_get_record|certificate/i.test(x?.message || '')) return 'the secure connection failed (try the other security setting: 587 → STARTTLS, 465 → SSL / TLS).'
  if (x?.responseCode === 550 || x?.responseCode === 553 || x?.responseCode === 554) return 'the server refused the sender or the recipient (' + (x.message || '') + ').'
  return x?.message || String(e)
}

/** the form as settings to send with (an empty password keeps the saved one) */
async function configOf(d: EmailSettingsForm): Promise<SmtpConfig> {
  const saved = await mailConfig(await payloadClient())
  const host = d.host.trim()
  if (!host) throw new Error('Enter the SMTP server.')
  return {
    source: 'backoffice', enabled: true, host, port: d.port, security: d.security, user: d.user,
    password: d.password || (saved?.source === 'backoffice' ? saved.password : ''),
    from: fromLine(d.fromName || 'TalkBie', d.fromAddress || 'no-reply@' + host.replace(/^smtp\./, '')),
    replyTo: d.replyTo || undefined,
  }
}

/** Connect, sign in, and send a test email to `to` (default: me). */
export async function testEmailSettings(form: EmailSettingsForm, to?: string) {
  return run(async () => {
    const me = await actionUser('owner')
    if (!nodemailer()) throw new Error('The email package isn’t installed on the server yet: run `pnpm --filter @oddsclub/api add nodemailer`, then deploy again.')
    const c = await configOf(emailSettingsSchema.parse(form))
    const dest = (to || me.email || '').trim()
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(dest)) throw new Error('Enter an address to send the test to.')
    const t = transportFor(c, false)
    if (!t) throw new Error('The email package isn’t installed on the server.')
    try {
      await t.verify()
      await t.sendMail({ from: c.from, to: dest, ...(c.replyTo ? { replyTo: c.replyTo } : {}), subject: 'TalkBie email test', text: 'This test email shows that TalkBie can send email (sign-in codes) with these settings.', ...mailHtml({ title: 'Email works', intro: ['This test email shows that TalkBie can send email (sign-in codes) with these settings.'], footer: 'Sent from the TalkBie back office to ' + dest + '.' }) })
    } catch (e) {
      throw new Error('It didn’t work: ' + explain(e))
    } finally {
      t.close?.()
    }
    return { to: dest }
  })
}

/** Save (after checking that the server accepts the sign-in). */
export async function saveEmailSettings(form: EmailSettingsForm) {
  return run(async () => {
    await actionUser('owner')
    const d = emailSettingsSchema.parse(form)
    if (d.password && !encryptionOn()) throw new Error('The server has no CHAT_MASTER_KEY, so the password can’t be stored safely. Set it first (docs/ENCRYPTION.md).')
    const payload = await payloadClient()
    const old = await storedMailSettings(payload)
    if (d.host && d.enabled && nodemailer()) {
      const t = transportFor(await configOf(d), false)
      try { await t?.verify() } catch (e) { throw new Error('Not saved: ' + explain(e)) } finally { t?.close?.() }
    }
    await payload.updateGlobal({
      slug: 'email-settings', overrideAccess: true,
      data: {
        enabled: d.enabled, host: d.host || null, port: d.port, security: d.security, user: d.user || null,
        password: d.password ? sealMailPassword(d.password) : d.host ? old.password ?? null : null,
        fromName: d.fromName || null, fromAddress: d.fromAddress || null, replyTo: d.replyTo || null,
        lastError: null, lastErrorAt: null,
      } as never,
    })
    forgetMailSettings()
    revalidatePath('/admin/settings/email')
  })
}

/** Remove the back-office settings (the server's .env, if it has SMTP_*, is used again). */
export async function clearEmailSettings() {
  return run(async () => {
    await actionUser('owner')
    const payload = await payloadClient()
    await payload.updateGlobal({ slug: 'email-settings', overrideAccess: true, data: { host: null, user: null, password: null, fromName: null, fromAddress: null, replyTo: null, lastOkAt: null, lastError: null, lastErrorAt: null } as never })
    forgetMailSettings()
    revalidatePath('/admin/settings/email')
  })
}
