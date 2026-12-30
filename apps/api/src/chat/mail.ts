/*
 * Email (sign-in codes, security notices). Sent by SMTP through the "nodemailer" package, loaded when first needed (like
 * web-push).
 *
 * Settings, in this order:
 *  1. the back office → Settings → Email (global `email-settings`, owners only; the password is stored locked with
 *     CHAT_MASTER_KEY), when its server name is filled in;
 *  2. otherwise the server's .env: SMTP_HOST, SMTP_PORT (587), SMTP_SECURE (true for port 465), SMTP_USER, SMTP_PASS,
 *     MAIL_FROM ("TalkBie <no-reply@…>").
 * Changes made in the back office apply at once (no restart).
 *
 * Development only (NODE_ENV ≠ production) with MAIL_TEST=on: nothing is sent; the last 200 emails are kept in memory and
 * shown by GET /docs/test-mail?to=<address>, so sign-in can be tried without an SMTP account.
 */
import { isReviewEmail } from './review'
import type { Payload } from 'payload'
import { createRequire } from 'module'
import { openWithMaster, sealWithMaster } from './crypto'

import type { MailAttachment } from './mail-template'

export type Mail = { to: string; subject: string; text: string; html?: string; attachments?: MailAttachment[] }
type Transport = { sendMail: (m: Mail & { from: string; replyTo?: string }) => Promise<unknown>; verify: () => Promise<unknown>; close?: () => void }
type Nodemailer = { createTransport: (o: Record<string, unknown>) => Transport }

/** What the server needs to send (the password in clear, in memory only). */
export type SmtpConfig = { source: 'backoffice' | 'env'; enabled: boolean; host: string; port: number; security: 'starttls' | 'ssl' | 'none'; user: string; password: string; from: string; replyTo?: string }

const env = (k: string) => (process.env[k] || '').trim()
export const testMailOn = () => process.env.NODE_ENV !== 'production' && /^(on|true|1)$/i.test(env('MAIL_TEST'))

/* the stored password: locked with the master key, bound to this use */
const AAD = 'email:smtp-password'
export const sealMailPassword = (plain: string) => sealWithMaster(plain, AAD)
const openMailPassword = (stored?: string | null) => (stored ? openWithMaster(stored, AAD) || '' : '')

/** Is the "nodemailer" package installed on this server? */
let lib: Nodemailer | null | undefined
export function nodemailer(): Nodemailer | null {
  if (lib !== undefined) return lib
  try { lib = createRequire(import.meta.url)('nodemailer') as Nodemailer } catch { lib = null }
  return lib
}

type Stored = { enabled?: boolean | null; host?: string | null; port?: number | null; security?: string | null; user?: string | null; password?: string | null; fromName?: string | null; fromAddress?: string | null; replyTo?: string | null; lastOkAt?: string | null; lastError?: string | null; lastErrorAt?: string | null }
const g = globalThis as unknown as { __ocMail?: { at: number; stored: Stored } | null; __ocMailTransport?: { key: string; t: Transport } | null }

/** The back-office settings as stored (cached 30 s; `forgetMailSettings` after a change). */
export async function storedMailSettings(payload: Payload): Promise<Stored> {
  const c = g.__ocMail
  if (c && Date.now() - c.at < 30_000) return c.stored
  let stored: Stored = {}
  try { stored = (await payload.findGlobal({ slug: 'email-settings', depth: 0, overrideAccess: true, showHiddenFields: true })) as unknown as Stored } catch { /* not there yet */ }
  g.__ocMail = { at: Date.now(), stored }
  return stored
}
export const forgetMailSettings = () => { g.__ocMail = null }

export function fromLine(name: string | null | undefined, address: string) {
  const n = (name || '').replace(/["\r\n<>]/g, '').trim()
  return n ? `"${n}" <${address}>` : address
}

/** The settings in use: the back office's when its server name is set, else .env; null when neither is. */
export async function mailConfig(payload: Payload): Promise<SmtpConfig | null> {
  const s = await storedMailSettings(payload)
  if (s.host && s.host.trim()) {
    const host = s.host.trim()
    return {
      source: 'backoffice', enabled: s.enabled !== false, host, port: Number(s.port) || 587,
      security: s.security === 'ssl' || s.security === 'none' ? s.security : 'starttls',
      user: (s.user || '').trim(), password: openMailPassword(s.password),
      from: fromLine(s.fromName || 'TalkBie', (s.fromAddress || '').trim() || 'no-reply@' + host.replace(/^smtp\./, '')),
      replyTo: (s.replyTo || '').trim() || undefined,
    }
  }
  if (!env('SMTP_HOST')) return null
  const port = Number(env('SMTP_PORT')) || 587
  return {
    source: 'env', enabled: true, host: env('SMTP_HOST'), port,
    security: /^(1|true|on|yes)$/i.test(env('SMTP_SECURE')) || port === 465 ? 'ssl' : 'starttls',
    user: env('SMTP_USER'), password: env('SMTP_PASS'),
    from: env('MAIL_FROM') || 'TalkBie <no-reply@' + env('SMTP_HOST').replace(/^smtp\./, '') + '>',
  }
}

/** A connection for these settings (kept and reused while they don't change). */
export function transportFor(c: SmtpConfig, keep = true): Transport | null {
  const nm = nodemailer()
  if (!nm) return null
  const key = JSON.stringify([c.host, c.port, c.security, c.user, c.password])
  if (keep && g.__ocMailTransport?.key === key) return g.__ocMailTransport.t
  const t = nm.createTransport({
    host: c.host, port: c.port,
    secure: c.security === 'ssl',
    requireTLS: c.security === 'starttls',
    ignoreTLS: c.security === 'none',
    ...(c.user ? { auth: { user: c.user, pass: c.password } } : {}),
    connectionTimeout: 15_000, greetingTimeout: 10_000, socketTimeout: 30_000,
  })
  if (keep) { g.__ocMailTransport?.t.close?.(); g.__ocMailTransport = { key, t } }
  return t
}

/** Can this server send email (or keep test emails)? */
export async function mailReady(payload: Payload) {
  if (testMailOn()) return true
  const c = await mailConfig(payload)
  return !!c && c.enabled && !!nodemailer()
}

/** Remember how the last send went (shown in the back office). At most once a minute for successes. */
async function note(payload: Payload, ok: boolean, error?: string) {
  try {
    const s = await storedMailSettings(payload)
    if (ok && s.lastOkAt && Date.now() - Date.parse(s.lastOkAt) < 60_000 && !s.lastError) return
    const data = ok ? { lastOkAt: new Date().toISOString(), lastError: null, lastErrorAt: null } : { lastError: (error || 'Sending failed').slice(0, 300), lastErrorAt: new Date().toISOString() }
    await payload.updateGlobal({ slug: 'email-settings', data: data as never, overrideAccess: true })
    forgetMailSettings()
  } catch { /* status only */ }
}

/** Send one email; true when it left (or was kept as a test email). Never throws. */
export async function sendMail(payload: Payload, m: Mail): Promise<boolean> {
  if (isReviewEmail(m.to)) return true   // (the store reviewers' addresses don't exist: a letter would only come back)
  if (testMailOn()) {
    const box = (testBox.__ocTestMail ||= [])
    box.unshift({ ...m, at: Date.now() })
    box.length = Math.min(box.length, 200)
    console.log(`[mail] test → ${m.to}: ${m.subject}`)
    return true
  }
  const c = await mailConfig(payload)
  if (!c || !c.enabled) return false
  const t = transportFor(c)
  if (!t) { console.error('[mail] the "nodemailer" package is not installed (pnpm --filter @oddsclub/api add nodemailer): email is off'); return false }
  try {
    await t.sendMail({ from: c.from, ...(c.replyTo ? { replyTo: c.replyTo } : {}), ...m })
    if (c.source === 'backoffice') void note(payload, true)
    return true
  } catch (e) {
    const msg = (e as Error).message
    console.error('[mail] sending failed: ' + msg)
    if (c.source === 'backoffice') void note(payload, false, msg)
    return false
  }
}

const testBox = globalThis as unknown as { __ocTestMail?: (Mail & { at: number })[] }
/** test emails to one address, newest first (development only) */
export const testMails = (to: string) => (testBox.__ocTestMail || []).filter((m) => m.to === to.trim().toLowerCase())
