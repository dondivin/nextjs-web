// @vitest-environment node
// The Terms and agreements the seed puts in the database: which ones it replaces, and which it leaves alone.
// Needs an empty database of its own: TEST_DATABASE_URL=mongodb://127.0.0.1:<port>/<name> (left out: only the first part runs).
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { isOldTerms, TERMS, termsRows } from '@/seed/terms'
import { OLD_RULE_TITLES, TERMS_1 } from '@/seed/terms-old'

const db = process.env.TEST_DATABASE_URL || ''
if (db) { process.env.DATABASE_URL = db; process.env.OC_AUTO_SEED = 'false' }
const row = (r: { icon: string; en: string[]; fr: string[] }) => ({ icon: r.icon as 'shield', title: [{ locale: 'en', value: r.en[0] }, { locale: 'fr', value: r.fr[0] }], body: [{ locale: 'en', value: r.en[1] }, { locale: 'fr', value: r.fr[1] }] })
const first = () => TERMS_1.map(row)
const house = (i: number) => OLD_RULE_TITLES[i].map((t) => row({ icon: 'shield', en: [t, 'x'], fr: [t, 'x'] }))

describe('the terms', () => {
  it('are complete in both languages, with the same points', () => {
    expect(TERMS.length).toBe(16)
    for (const t of TERMS) {
      for (const [title, body, ...more] of [t.en, t.fr]) expect([title.length > 3, title.length < 45, body.length > 80, more.length], title).toEqual([true, true, true, 0])
      expect(t.en[1].split('\n').length, t.en[0]).toBe(t.fr[1].split('\n').length)
    }
  })
  it('knows the old ones, and leaves those the team changed', () => {
    expect([first(), house(0), house(1)].map(isOldTerms)).toEqual([true, true, true])
    const edited = first(); edited[2].body[1].value += ' Merci.'
    expect([edited, first().slice(1), termsRows(), [], null].map(isOldTerms)).toEqual([false, false, false, false, false])
  })
})

describe.skipIf(!/^mongodb:\/\/127\.0\.0\.1:\d+\//.test(db))('the seed', () => {
  /* eslint-disable @typescript-eslint/no-explicit-any */
  let payload: any, seed: typeof import('@/seed/seed').seed
  const put = (rules: unknown) => payload.updateGlobal({ slug: 'chat-settings', data: { rules, maxLength: 777, bannedWords: [{ word: 'kept' }] } })
  const now = async () => { const c = await payload.findGlobal({ slug: 'chat-settings' }); return { en: c.rules.map((r: any) => r.title.find((x: any) => x.locale === 'en').value), max: c.maxLength, banned: c.bannedWords.map((w: any) => w.word) } }
  const today = { en: TERMS.map((t) => t.en[0]), max: 777, banned: ['kept'] }
  beforeAll(async () => {
    const { getPayload } = await import('payload')
    payload = await getPayload({ config: (await import('@/payload.config')).default })
    seed = (await import('@/seed/seed')).seed
    await seed(payload)
  }, 90_000)
  afterAll(async () => { await payload?.db?.destroy?.() })

  it('a new database gets them', async () => { expect((await now()).en).toEqual(today.en) })
  it('untouched old terms are replaced by themselves; the other settings stay', async () => {
    for (const old of [first(), house(0), house(1)]) { await put(old); await seed(payload); expect(await now()).toEqual(today) }
  }, 60_000)
  it('changed terms stay, until --force-terms, which prints them first', async () => {
    const mine = first(); mine[0].title[0].value = 'Our own words'
    await put(mine)
    await seed(payload)
    expect((await now()).en[0]).toBe('Our own words')
    const said: string[] = [], info = payload.logger.info
    payload.logger.info = (m: string) => { said.push(String(m)) }
    try { await seed(payload, { forceTerms: true }) } finally { payload.logger.info = info }
    expect(await now()).toEqual(today)
    expect(said.join('\n')).toContain('Our own words')
  }, 60_000)
})
