// Translation by Google, with a stand-in for Google: which messages may go, asked once, the monthly limit, gone with the message.
// Needs a database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name> (left out: only the first part runs).
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'

const db = process.env.TEST_DATABASE_URL || ''
process.env.GOOGLE_TRANSLATE_KEY = 'test-key-0123456789-abcdef'
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }

const asked: { q: string; target: string; url: string; key: string | null }[] = []
let google: () => Response = () => Response.json({ data: { translations: [{ translatedText: 'Who is going?', detectedSourceLanguage: 'rn' }] } })
const real = globalThis.fetch
vi.stubGlobal('fetch', async (url: string, init?: RequestInit) => {
  if (!String(url).startsWith('https://translation.googleapis.com/')) return real(url, init)
  const b = JSON.parse(String(init?.body))
  asked.push({ q: b.q, target: b.target, url: String(url), key: new Headers(init?.headers).get('x-goog-api-key') })
  await new Promise((r) => setTimeout(r, 30))
  return google()
})

describe('names and configuration', () => {
  it('names languages for the reader; nothing without a key', async () => {
    const { languageName, translateConfig } = await import('@/chat/translate')
    expect([languageName('rn', 'en'), languageName('fr', 'fr'), languageName('sw', 'en'), languageName('zh-CN', 'en'), languageName('xx-bad!', 'en')]).toEqual(['Kirundi', 'Français', 'Swahili', 'Chinese', 'xx-bad!'])
    expect(translateConfig('en')!.langs.slice(0, 5).map((l) => l.name)).toEqual(['English', 'French', 'Kirundi', 'Kinyarwanda', 'Swahili'])
    expect(translateConfig('fr')!.langs.every((l) => l.name !== l.code)).toBe(true)
    const k = process.env.GOOGLE_TRANSLATE_KEY
    process.env.GOOGLE_TRANSLATE_KEY = ''
    expect(translateConfig('en')).toBeNull()
    process.env.GOOGLE_TRANSLATE_KEY = k
  })
})

describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('translate', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, tr: typeof import('@/chat/translate'), chat: typeof import('@/chat/service'), ana: any, ben: any
  const as = (m: any) => ({ payload, t: (k: string) => k, viewer: m ? { kind: 'member', uid: String(m.id) } : { kind: 'anon', uid: null }, member: m, staff: null, perms: {} }) as any
  const write = (room: string, text: string, more = {}) => payload.create({ collection: 'chat-messages', data: { room, text, author: ben.id, ...more }, overrideAccess: true })
  const err = (p: Promise<unknown>) => p.then(() => 'ok', (e) => `${e.status} ${e.message}`)
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    tr = await import('@/chat/translate'); chat = await import('@/chat/service')
    const member = (n: string) => payload.create({ collection: 'members', data: { displayName: n, email: `${n}-${Date.now()}@example.test`, password: 'x-test-password-1', status: 'active' }, overrideAccess: true })
    ana = await member('Ana'); ben = await member('Ben')
  }, 60_000)
  afterAll(async () => { await payload?.db?.destroy?.() })

  it('a message of the lounge: asked once for everyone, kept, again after an edit', async () => {
    const m = await write('lounge', 'Ninde agiye?')
    const ask = (to = 'en') => tr.translate(as(ana), { id: String(m.id), to, locale: 'fr' })
    const all = await Promise.all([ask(), ask(), tr.translate(as(ben), { id: String(m.id), to: 'en' })])
    expect(all[0]).toEqual({ text: 'Who is going?', from: 'rn', name: 'Kirundi' })
    expect(asked).toEqual([{ q: 'Ninde agiye?', target: 'en', url: 'https://translation.googleapis.com/language/translate/v2', key: 'test-key-0123456789-abcdef' }])
    await ask()
    expect(asked.length).toBe(1)
    await ask('fr')
    expect(asked.length).toBe(2)
    await payload.update({ collection: 'chat-messages', id: m.id, data: { text: 'Ninde azoza?', editedAt: new Date().toISOString() }, overrideAccess: true })
    await ask()
    expect(asked[2].q).toBe('Ninde azoza?')
    // deleted: its translations go
    const left = async () => (await payload.count({ collection: 'chat-translations', where: { message: { equals: String(m.id) } }, overrideAccess: true })).totalDocs
    expect(await left()).toBe(2)
    await chat.remove(as(ben), { id: String(m.id) })
    expect(await left()).toBe(0)
    expect(await err(ask())).toBe('404 chat.quoteGone')
  })

  it('private, help and encrypted chats never go to Google', async () => {
    const n = asked.length, a = String(ana.id), b = String(ben.id)
    const pair = [a, b].sort().join('_')
    const group = (e2ee: boolean | undefined, i: number) => payload.create({ collection: 'chat-rooms', data: { name: 'G' + i, kind: 'group', visibility: 'members', join: 'request', active: true, ...(e2ee === undefined ? {} : { e2ee }) }, overrideAccess: true })
    const open = await group(undefined, 1), shut = await group(true, 2)
    for (const g of [open, shut]) await payload.create({ collection: 'chat-room-members', data: { room: g.id, member: ana.id, status: 'member', key: `${g.id}_${a}` }, overrideAccess: true })
    for (const [room, want] of [[`pm:${pair}`, '403 tr.err.private'], [`dm:${a}`, '403 tr.err.private'], [`g:${shut.id}`, '403 tr.err.private'], [`g:${open.id}`, 'ok']] as const) {
      const m = await write(room, 'Amakuru?')
      expect([room, await err(tr.translate(as(ana), { id: String(m.id), to: 'en' }))]).toEqual([room, want])
    }
    expect(asked.length).toBe(n + 1)
    const other = await write(`g:${open.id}`, 'Ego')
    expect(await err(tr.translate(as(ben), { id: String(other.id), to: 'en' }))).not.toBe('ok')   // (not a member of it)
    expect(await err(tr.translate(as(null), { id: String(other.id), to: 'en' }))).toBe('401 chat.signInToJoin')
    expect(await err(tr.translate(as(ana), { id: String(other.id), to: 'constructor' }))).toBe('400 tr.err.language')
  })

  it('a failure costs nothing; the monthly limit is never passed, also by many at once', async () => {
    const used = async () => (await payload.find({ collection: 'translate-usage', overrideAccess: true })).docs[0].chars
    const was = await used(), ok = google
    google = () => new Response('no', { status: 403 })
    const m = await write('lounge', 'Murakoze')
    expect(await err(tr.translate(as(ana), { id: String(m.id), to: 'en' }))).toBe('502 tr.err.failed')
    expect(await used()).toBe(was)
    google = ok
    process.env.TRANSLATE_MONTHLY_CHARS = String(was + 25)
    const many = await Promise.all(Array.from({ length: 6 }, () => write('lounge', '0123456789')))
    const got = await Promise.all(many.map((x) => err(tr.translate(as(ana), { id: String(x.id), to: 'en' }))))
    expect(got.filter((x) => x === '429 tr.err.limit').length).toBeGreaterThanOrEqual(4)
    expect(await used()).toBeLessThanOrEqual(was + 25)
    delete process.env.TRANSLATE_MONTHLY_CHARS
  })
})
