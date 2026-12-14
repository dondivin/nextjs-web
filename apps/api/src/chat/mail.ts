/*
 * Email (sign-in codes). Sent by SMTP through the "nodemailer" package, loaded when first needed (like web-push): without
 * it, or without SMTP_HOST, email is off.
 *
 *   SMTP_HOST, SMTP_PORT (587), SMTP_SECURE (true for port 465), SMTP_USER, SMTP_PASS, MAIL_FROM ("OddsClub <no-reply@…>")
 *
 * Development only (NODE_ENV ≠ production) with MAIL_TEST=on: nothing is sent; the last 200 emails are kept in memory and
 * shown by GET /docs/test-mail?to=<address>, so sign-in can be tried without an SMTP account.
 */
import { createRequire } from 'module'

export type Mail = { to: string; subject: string; text: string; html?: string }
type Transport = { sendMail: (m: Mail & { from: string }) => Promise<unknown> }
type Nodemailer = { createTransport: (o: Record<string, unknown>) => Transport }

const env = (k: string) => (process.env[k] || '').trim()
export const testMailOn = () => process.env.NODE_ENV !== 'production' && /^(on|true|1)$/i.test(env('MAIL_TEST'))

let transport: Transport | null | undefined
function smtp(): Transport | null {
  if (transport !== undefined) return transport
  transport = null
  if (!env('SMTP_HOST')) return null
  try {
    const nm = createRequire(import.meta.url)('nodemailer') as Nodemailer
    const port = Number(env('SMTP_PORT')) || 587
    transport = nm.createTransport({
      host: env('SMTP_HOST'), port,
      secure: /^(1|true|on|yes)$/i.test(env('SMTP_SECURE')) || port === 465,
      ...(env('SMTP_USER') ? { auth: { user: env('SMTP_USER'), pass: env('SMTP_PASS') } } : {}),
    })
  } catch {
    console.error('[mail] the "nodemailer" package is not installed (pnpm --filter @oddsclub/api add nodemailer): email is off')
  }
  return transport
}

/** Can this server send email (or keep test emails)? */
export const mailReady = () => testMailOn() || !!smtp()

/** Send one email; true when it left (or was kept as a test email). Never throws. */
export async function sendMail(m: Mail): Promise<boolean> {
  if (testMailOn()) {
    const box = (testBox.__ocTestMail ||= [])
    box.unshift({ ...m, at: Date.now() })
    box.length = Math.min(box.length, 200)
    console.log(`[mail] test → ${m.to}: ${m.subject}`)
    return true
  }
  const t = smtp()
  if (!t) return false
  try {
    await t.sendMail({ from: env('MAIL_FROM') || 'OddsClub <no-reply@' + (env('SMTP_HOST').replace(/^smtp\./, '') || 'localhost') + '>', ...m })
    return true
  } catch (e) {
    console.error('[mail] sending failed: ' + (e as Error).message)
    return false
  }
}

const testBox = globalThis as unknown as { __ocTestMail?: (Mail & { at: number })[] }
/** test emails to one address, newest first (development only) */
export const testMails = (to: string) => (testBox.__ocTestMail || []).filter((m) => m.to === to.trim().toLowerCase())
