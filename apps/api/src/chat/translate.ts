/*
 * Messages translated by Google (Cloud Translation, `GOOGLE_TRANSLATE_KEY`; empty = off).
 *  - only in the open rooms, which this server can read anyway: the lounge, the match rooms, channels and groups without
 *    end-to-end encryption. Private chats, the help chat and encrypted groups are refused here, whatever the app asks: their
 *    messages are translated by the phone itself or not at all (owner, 30 Dec 2026).
 *  - Google gets the text and the language wanted; never who wrote it, who asks or where.
 *  - each message is asked once per language: the answer is kept (encrypted like the message) for a month, and goes with it.
 *  - `TRANSLATE_MONTHLY_CHARS` (500 000, what Google gives free each month) is never passed: then the app says so and the
 *    phone does what it can. 0 = no limit.
 */
import type { Payload } from 'payload'
import { groupIdOf, roomAccess } from './groups'
import { isSealed } from './e2ee'
import { perMinute } from './rate'
import { ChatError, loadMessage, type Ctx } from './service'

const API = 'https://translation.googleapis.com/language/translate/v2'
const TIMEOUT_MS = 10_000
const KEEP_MS = 30 * 86400e3
const FREE = 500_000

const key = () => (process.env.GOOGLE_TRANSLATE_KEY || '').trim()
export const translateOn = () => /^[\w-]{20,200}$/.test(key())
const monthly = () => { const v = (process.env.TRANSLATE_MONTHLY_CHARS || '').trim(); return /^\d+$/.test(v) ? Number(v) : FREE }

/** the languages offered to translate into: the region's first, then the big ones */
const INTO = ['en', 'fr', 'rn', 'rw', 'sw', 'ln', 'lg', 'am', 'ar', 'de', 'es', 'hi', 'it', 'ja', 'ko', 'nl', 'pl', 'pt', 'ru', 'so', 'tr', 'uk', 'zh-CN']
/** (people say Kirundi, not Rundi) */
const OWN: Record<string, string> = { rn: 'Kirundi', rw: 'Kinyarwanda' }

/** "Kirundi", "French": a language's name for the people reading in `locale` */
export function languageName(code: string, locale: string) {
  const base = code.split('-')[0].toLowerCase()
  if (OWN[base]) return OWN[base]
  let name: string | undefined
  try { name = new Intl.DisplayNames([locale, 'en'], { type: 'language', fallback: 'none' }).of(code === 'zh-CN' ? 'zh' : code) } catch { /* not a language */ }
  return name ? name[0].toLocaleUpperCase(locale) + name.slice(1) : code
}

/** for the app's GET /chat-api/config: null = no translation by the server */
export const translateConfig = (locale: string) => (translateOn() ? { langs: INTO.map((code) => ({ code, name: languageName(code, locale) })) } : null)

type Done = { text: string; from: string }

/** what Google answers; throws when there is no usable answer */
export async function askGoogle(text: string, to: string): Promise<Done> {
  const r = await fetch(API, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-goog-api-key': key() },   // (in a header: an address ends up in logs)
    body: JSON.stringify({ q: text, target: to, format: 'text' }),
    signal: AbortSignal.timeout(TIMEOUT_MS), redirect: 'error', cache: 'no-store',
  })
  if (!r.ok) throw new Error('Google answered ' + r.status)
  const t = ((await r.json()) as { data?: { translations?: { translatedText?: unknown; detectedSourceLanguage?: unknown }[] } })?.data?.translations?.[0]
  if (typeof t?.translatedText !== 'string' || !t.translatedText.trim()) throw new Error('Google answered nothing')
  return { text: t.translatedText, from: typeof t.detectedSourceLanguage === 'string' ? t.detectedSourceLanguage.slice(0, 12) : '' }
}

/** the characters used this month, counted before Google is asked; false: they would pass the limit */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const usage = (payload: Payload): any => (payload.db as any).collections['translate-usage']
const count = (payload: Payload, n: number) => {
  const add = () => usage(payload).findOneAndUpdate({ month: new Date().toISOString().slice(0, 7) }, { $inc: { chars: n } }, { upsert: true, returnDocument: 'after', lean: true })
  return add().catch((e: { code?: number }) => { if (e?.code === 11000) return add(); throw e }) as Promise<{ chars: number }>   // (two at once made the month's row)
}
async function reserve(payload: Payload, n: number) {
  const max = monthly(), now = await count(payload, n)
  if (!max || now.chars <= max) return true
  await count(payload, -n)
  return false
}

const running = new Map<string, Promise<Done>>()
const allow = perMinute(30)

/** `translate` {id, to} → { text, from, name }: message `id` in language `to`; `from`: the language it was in, `name`: for the reader */
export async function translate(ctx: Ctx, b: Record<string, unknown>) {
  if (!ctx.viewer.uid) throw new ChatError(ctx.t('chat.signInToJoin'), 401)
  const to = typeof b.to === 'string' && INTO.includes(b.to) ? b.to : null
  if (!to || !translateOn()) throw new ChatError(ctx.t('tr.err.language'), 400)
  const doc = await loadMessage(ctx, b.id), room = String(doc.room), gid = groupIdOf(room)
  const group = gid ? (await roomAccess(ctx.payload, ctx.viewer, gid))?.room : null
  if (room.startsWith('pm:') || room.startsWith('dm:') || isSealed(doc) || (gid && (!group || group.e2ee))) throw new ChatError(ctx.t('tr.err.private'), 403)
  const text = String(doc.text || '').trim()
  if (!text || doc.poll || doc.card || doc.event || doc.note || doc.call) throw new ChatError(ctx.t('tr.err.nothing'), 400)
  const locale = typeof b.locale === 'string' && /^[a-z]{2,3}(-[A-Za-z]{2,4})?$/.test(b.locale) ? b.locale : 'en'
  const answer = (d: Done) => ({ text: d.text, from: d.from, name: d.from ? languageName(d.from, locale) : '' })

  const version = String(doc.editedAt || doc.createdAt), slot = `${doc.id}:${to}`
  const kept = (await ctx.payload.find({ collection: 'chat-translations', where: { slot: { equals: slot } }, limit: 1, depth: 0, overrideAccess: true })).docs[0]
  if (kept && kept.version === version && kept.text) return answer({ text: kept.text, from: kept.from || '' })
  if (!allow(ctx.viewer.uid)) throw new ChatError(ctx.t('tr.err.tooFast'), 429)

  // (the same message asked by many at once: one question)
  const once = slot + ':' + version
  let ask = running.get(once)
  if (!ask) {
    ask = (async () => {
      if (!(await reserve(ctx.payload, [...text].length))) throw new ChatError(ctx.t('tr.err.limit'), 429)
      let done: Done
      try { done = await askGoogle(text, to) } catch (e) {
        ctx.payload.logger.warn(`[translate] ${(e as Error)?.message || 'failed'}`)   // (never the text)
        await count(ctx.payload, -[...text].length).catch(() => {})
        throw new ChatError(ctx.t('tr.err.failed'), 502)
      }
      const data = { slot, message: String(doc.id), room, version, text: done.text, from: done.from, at: new Date().toISOString() }
      try {
        if (kept) await ctx.payload.update({ collection: 'chat-translations', id: kept.id, data, overrideAccess: true })
        else await ctx.payload.create({ collection: 'chat-translations', data, overrideAccess: true })
      } catch { /* kept by another process first */ }
      // (deleted while Google was asked: nothing of it stays)
      const now = await ctx.payload.findByID({ collection: 'chat-messages', id: doc.id, depth: 0, overrideAccess: true, disableErrors: true, select: { deleted: true } })
      if (!now || now.deleted) await dropTranslations(ctx.payload, String(doc.id))
      return done
    })()
    running.set(once, ask)
    ask.catch(() => {}).finally(() => running.delete(once))
  }
  return answer(await ask)
}

/** a message is deleted or gone: what it said in other languages too */
export const dropTranslations = (payload: Payload, message: string) =>
  payload.delete({ collection: 'chat-translations', where: { message: { equals: message } }, overrideAccess: true })

/** older than a month (the clean-up timer) */
export async function dropOldTranslations(payload: Payload) {
  await payload.delete({ collection: 'chat-translations', where: { at: { less_than: new Date(Date.now() - KEEP_MS).toISOString() } }, overrideAccess: true }).catch(() => {})
}
